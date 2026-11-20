import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/cloud_async.dart';
import 'auth_service.dart';

/// No se pudo eliminar la cuenta; el mensaje ya está en español.
class AccountDeletionException implements Exception {
  const AccountDeletionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Traduce un error del borrado de cuenta a un mensaje claro (es).
String accountDeletionErrorMessage(Object error) {
  if (error is AccountDeletionException) return error.message;
  if (error is TimeoutException) {
    return 'El servidor tardó demasiado. Revisa tu conexión e inténtalo de nuevo';
  }
  if (error is GoogleSignInException) {
    if (error.code == GoogleSignInExceptionCode.canceled) {
      return 'Cancelaste la verificación con Google. No se borró nada';
    }
    return 'No se pudo verificar con Google. Inténtalo de nuevo';
  }
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'La contraseña no es correcta';
      case 'requires-recent-login':
        return 'Por seguridad, cierra sesión, vuelve a entrar y repite la '
            'operación';
      case 'network-request-failed':
        return 'Sin conexión. Revisa tu internet e inténtalo de nuevo';
      case 'too-many-requests':
        return 'Demasiados intentos. Prueba de nuevo más tarde';
      case 'user-not-found':
        return 'La cuenta ya no existe';
      default:
        return 'No se pudo eliminar la cuenta (${error.code})';
    }
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'El servidor no permitió borrar los datos. Inténtalo de nuevo';
      case 'unavailable':
      case 'network-request-failed':
        return 'Sin conexión. Revisa tu internet e inténtalo de nuevo';
      default:
        return 'No se pudieron borrar tus datos (${error.code})';
    }
  }
  return 'No se pudo eliminar la cuenta. Inténtalo de nuevo';
}

/// Contrato del borrado de cuenta (los tests usan un doble).
abstract class AccountDeleter {
  /// `true` si la cuenta usa correo y contraseña, y por tanto hay que pedirla
  /// para confirmar la operación.
  bool get needsPassword;

  /// Borra la cuenta y **todos** sus datos.
  ///
  /// [password] solo se usa en cuentas de correo/contraseña. Las cuentas de
  /// Google se verifican con el diálogo de Google.
  Future<void> deleteAccount({String? password});
}

/// Borra la cuenta del usuario y todo lo que tiene en Firestore (Play Store).
///
/// Orden pensado para no dejar restos:
/// 1. Se verifica de nuevo al usuario (Firebase exige un inicio de sesión
///    reciente para borrar cuentas).
/// 2. Se borran las colecciones de `users/{uid}` y el documento del usuario.
/// 3. Se borra la cuenta de Firebase Auth.
///
/// Si el paso 1 falla, no se borra nada.
class AccountDeletionService implements AccountDeleter {
  AccountDeletionService({required this.db, required this.auth});

  final FirebaseFirestore db;
  final AuthService auth;

  /// Colecciones que guarda la app dentro de `users/{uid}`.
  static const List<String> _collections = [
    'transactions',
    'budgets',
    'categories',
    'debts',
  ];

  /// Tiempo máximo para cada fase de la operación.
  static const Duration _authTimeout = Duration(seconds: 45);
  static const Duration _dataTimeout = Duration(seconds: 60);

  @override
  bool get needsPassword {
    final user = auth.currentUser;
    if (user == null) return false;
    // Si entró con Google, no hay contraseña que pedir.
    return user.providerData.every((info) => info.providerId != 'google.com');
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    final user = auth.currentUser;
    if (user == null) {
      throw const AccountDeletionException(
        'No hay ninguna sesión abierta. Vuelve a iniciar sesión',
      );
    }

    await withTimeout(
      _reauthenticate(user, password),
      timeout: _authTimeout,
      message: 'El servidor tardó demasiado en verificar tu identidad',
    );

    await withTimeout(
      _deleteUserData(user.uid),
      timeout: _dataTimeout,
      message: 'El servidor tardó demasiado en borrar tus datos',
    );

    await withTimeout(
      user.delete(),
      timeout: _authTimeout,
      message: 'El servidor tardó demasiado en borrar la cuenta',
    );
  }

  /// Vuelve a verificar al usuario. Firebase lo exige para operaciones
  /// sensibles como borrar la cuenta.
  Future<void> _reauthenticate(User user, String? password) async {
    final isGoogle = user.providerData.any(
      (info) => info.providerId == 'google.com',
    );

    if (isGoogle) {
      final googleSignIn = GoogleSignIn.instance;
      await googleSignIn.initialize();

      final account = await googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AccountDeletionException(
          'Google no devolvió el token de identidad. Inténtalo de nuevo',
        );
      }

      await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
      return;
    }

    final email = user.email;
    final cleanPassword = password?.trim() ?? '';
    if (email == null || email.isEmpty) {
      throw const AccountDeletionException(
        'Esta cuenta no tiene correo. Cierra sesión y vuelve a entrar',
      );
    }
    if (cleanPassword.isEmpty) {
      throw const AccountDeletionException(
        'Escribe tu contraseña para confirmar',
      );
    }

    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password!),
    );
  }

  /// Borra las colecciones conocidas y, por último, el documento del usuario.
  ///
  /// Firestore no borra subcolecciones al borrar un documento, así que hay que
  /// vaciarlas una a una. Se hace por lotes de 400 para no pasarse del límite
  /// de 500 operaciones por lote.
  Future<void> _deleteUserData(String uid) async {
    final userDoc = db.collection('users').doc(uid);

    for (final name in _collections) {
      while (true) {
        final snapshot = await userDoc.collection(name).limit(400).get();
        if (snapshot.docs.isEmpty) break;

        final batch = db.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }

    await userDoc.delete();
  }
}
