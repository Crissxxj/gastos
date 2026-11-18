import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/category_repository.dart';
import '../services/auth_service.dart';

/// Inicialización de Firebase (lee `google-services.json`).
///
/// En Android no hay que pasar opciones: el plugin de Gradle inyecta la
/// configuración del proyecto.
final firebaseInitializationProvider = FutureProvider<void>((ref) async {
  await Firebase.initializeApp();
});

/// Instancia de Firestore compartida.
final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

/// Servicio de autenticación (correo/contraseña y Google).
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

/// Estado de la sesión: `User?` con emisión inmediata del valor actual.
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

/// Id del usuario con sesión abierta, o `null`.
final currentUserIdProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider).value?.uid;
});

/// Bootstrap del usuario nuevo: documento en `users/{uid}` + 12 categorías
/// por defecto si es su primera sesión (§6).
final bootstrapServiceProvider = Provider<UserBootstrapper>((ref) {
  return UserBootstrapService(
    db: ref.watch(firestoreProvider),
    categories: FirestoreCategoryRepository(
      db: ref.watch(firestoreProvider),
      userId: ref.watch(authServiceProvider).currentUser?.uid ?? '',
    ),
  );
});

/// Cierra la sesión y devuelve la app a la pantalla de login.
Future<void> signOutAndReset(WidgetRef ref) async {
  await ref.read(authServiceProvider).signOut();
}
