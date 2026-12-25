import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_config.dart';
import '../database/local_database.dart';
import '../security/biometric_service.dart';
import '../../features/auth/data/auth_repository.dart';

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  final db = LocalDatabase();
  ref.onDispose(db.close);
  return db;
});

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!AppConfig.isSupabaseConfigured) return null;
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

final biometricServiceProvider = Provider<BiometricSecurityService>((ref) {
  return BiometricSecurityService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    supabase: ref.watch(supabaseClientProvider),
    localDb: ref.watch(localDatabaseProvider),
    securityService: ref.watch(biometricServiceProvider),
  );
});

/// Default language for Morocco is Arabic ('ar').
final localeProvider = StateProvider<Locale>((ref) => const Locale('ar'));

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(localDatabaseProvider).watchPendingSyncCount();
});

class AuthController extends StateNotifier<AsyncValue<AuthUserState>> {
  AuthController(this._repo) : super(const AsyncValue.loading()) {
    init();
  }

  final AuthRepository _repo;

  Future<void> init() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repo.resolveInitialSession);
  }

  Future<void> continueAsGuest() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repo.enterGuestMode);
  }

  Future<void> signInWithEmail(String email, String password) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => _repo.signInWithEmail(email: email, password: password),
    );
  }

  Future<void> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String preferredLocale,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => _repo.signUpWithEmail(
        email: email,
        password: password,
        fullName: fullName,
        preferredLocale: preferredLocale,
      ),
    );
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repo.signInWithGoogle);
  }

  Future<void> signOut() async {
    await _repo.signOut();
    state = const AsyncValue.data(
      AuthUserState(mode: AuthMode.unauthenticated, userId: ''),
    );
  }

  Future<void> deleteAccount() async {
    await _repo.deleteAccount();
    state = const AsyncValue.data(
      AuthUserState(mode: AuthMode.unauthenticated, userId: ''),
    );
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<AuthUserState>>((ref) {
  return AuthController(ref.watch(authRepositoryProvider));
});
