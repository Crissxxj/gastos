import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/repositories/category_repository.dart';

/// Excepciones de la pantalla de login traducidas a mensajes claros (es).
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'El correo no tiene un formato válido';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Correo o contraseña incorrectos';
      case 'email-already-in-use':
        return 'Ya existe una cuenta con ese correo';
      case 'weak-password':
        return 'La contraseña es muy débil (mínimo 6 caracteres)';
      case 'user-disabled':
        return 'Esta cuenta está deshabilitada';
      case 'too-many-requests':
        return 'Demasiados intentos. Prueba de nuevo más tarde';
      case 'network-request-failed':
        return 'Sin conexión. Revisa tu internet e inténtalo de nuevo';
      default:
        return 'No se pudo iniciar sesión (${error.code})';
    }
  }
  if (error is FirebaseException && error.code == 'network-request-failed') {
    return 'Sin conexión. Revisa tu internet e inténtalo de nuevo';
  }
  return 'Algo salió mal. Inténtalo de nuevo';
}

/// Autenticación de la app (Fase 9): correo/contraseña y Google.
///
/// Las contraseñas **nunca** salen de la app sin cifrar: las gestiona
/// Firebase Auth, que solo acepta y devuelve tokens de sesión.
///
/// Todos los métodos tienen un tiempo límite: si el servidor no contesta, se
/// avisa al usuario en vez de dejarlo esperando (Fase 11).
class AuthService {
  AuthService();

  /// Tiempo máximo que se espera una respuesta del servidor de login.
  static const Duration requestTimeout = Duration(seconds: 30);

  /// Sesión de Firebase. Lazy: los dobles de prueba construyen la clase sin
  /// tener Firebase inicializado.
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Sesión actual, si la hay.
  User? get currentUser => _auth.currentUser;

  /// Cambios de sesión: emite `null` al cerrar sesión.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Registro con correo y contraseña.
  Future<User> signUp({
    required String email,
    required String password,
  }) async {
    final credential = await _auth
        .createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        )
        .timeout(
          requestTimeout,
          onTimeout: () => throw FirebaseAuthException(
            code: 'network-request-failed',
            message: 'El servidor tardó demasiado en responder',
          ),
        );
    return credential.user!;
  }

  /// Inicio de sesión con correo y contraseña.
  Future<User> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth
        .signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        )
        .timeout(
          requestTimeout,
          onTimeout: () => throw FirebaseAuthException(
            code: 'network-request-failed',
            message: 'El servidor tardó demasiado en responder',
          ),
        );
    return credential.user!;
  }

  /// Inicio de sesión con la cuenta de Google del teléfono.
  ///
  /// Si el usuario cancela el diálogo de Google devuelve `null` (no es un
  /// error: simplemente no inició sesión).
  Future<User?> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn.instance;
    await googleSignIn.initialize();

    final GoogleSignInAccount account;
    try {
      account = await googleSignIn.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }

    final tokens = account.authentication;
    final idToken = tokens.idToken;
    if (idToken == null) {
      throw FirebaseAuthException(
        code: 'google-no-token',
        message: 'Google no devolvió el token de identidad',
      );
    }

    final credential = await _auth
        .signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        )
        .timeout(
          requestTimeout,
          onTimeout: () => throw FirebaseAuthException(
            code: 'network-request-failed',
            message: 'El servidor tardó demasiado en responder',
          ),
        );
    return credential.user;
  }

  /// Cierra la sesión (Firebase y Google).
  Future<void> signOut() async {
    await _auth.signOut();
  }
}

/// Contrato del arranque de una cuenta (los tests usan un doble).
abstract class UserBootstrapper {
  /// Prepara la cuenta [uid]: documento del usuario y categorías por defecto.
  Future<void> ensureReady(String uid);
}

/// Prepara la cuenta nueva: crea el documento del usuario y siembra las 12
/// categorías por defecto si no tiene ninguna (§6, Fase 9).
///
/// Se llama en el primer arranque con sesión y justo después de cada
/// registro o inicio de sesión con Google.
class UserBootstrapService implements UserBootstrapper {
  UserBootstrapService({required this.db, required this.categories});

  final FirebaseFirestore db;
  final CategoryRepository categories;

  @override
  Future<void> ensureReady(String uid) async {
    // Con tiempo límite: si el servidor no contesta, la app sigue funcionando
    // (se reintentará al abrirla de nuevo) en vez de quedarse cargando
    // (Fase 11).
    final userDoc = db.collection('users').doc(uid);
    final snapshot = await userDoc.get().timeout(const Duration(seconds: 20));
    if (!snapshot.exists) {
      await userDoc
          .set({
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 20));
    }
    await categories.ensureDefaults().timeout(const Duration(seconds: 20));
  }
}
