import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_config.dart';
import '../../../core/database/local_database.dart';
import '../../../core/security/biometric_service.dart';

enum AuthMode { unauthenticated, guest, authenticated }

class AuthUserState {
  const AuthUserState({
    required this.mode,
    required this.userId,
    this.email,
    this.fullName,
  });

  final AuthMode mode;
  final String userId;
  final String? email;
  final String? fullName;

  bool get isGuest => mode == AuthMode.guest;
  bool get isAuthenticated => mode == AuthMode.authenticated;
}

class AuthRepository {
  AuthRepository({
    required SupabaseClient? supabase,
    required LocalDatabase localDb,
    required BiometricSecurityService securityService,
  })  : _supabase = supabase,
        _localDb = localDb,
        _securityService = securityService;

  final SupabaseClient? _supabase;
  final LocalDatabase _localDb;
  final BiometricSecurityService _securityService;
  static const _uuid = Uuid();

  Future<AuthUserState> resolveInitialSession() async {
    final session = _supabase?.auth.currentSession;
    if (session != null) {
      final user = session.user;
      return AuthUserState(
        mode: AuthMode.authenticated,
        userId: user.id,
        email: user.email,
        fullName: user.userMetadata?['full_name'] as String?,
      );
    }

    if (await _securityService.isGuestMode()) {
      final guestId = await _securityService.getGuestUserId() ?? 'guest-${_uuid.v4()}';
      await _securityService.setGuestMode(true, guestId: guestId);
      return AuthUserState(
        mode: AuthMode.guest,
        userId: guestId,
        fullName: 'Guest',
      );
    }

    return const AuthUserState(mode: AuthMode.unauthenticated, userId: '');
  }

  Future<AuthUserState> enterGuestMode() async {
    final existing = await _securityService.getGuestUserId();
    final guestId = existing ?? 'guest-${_uuid.v4()}';
    await _securityService.setGuestMode(true, guestId: guestId);
    return AuthUserState(
      mode: AuthMode.guest,
      userId: guestId,
      fullName: 'Guest',
    );
  }

  Future<AuthUserState> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    String preferredLocale = 'ar',
  }) async {
    final client = _requireSupabase();
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Sign up failed: no user returned');
    }

    await client.from('profiles').upsert({
      'id': user.id,
      'full_name': fullName.trim(),
      'preferred_locale': preferredLocale,
    });

    await _migrateGuestIfNeeded(user.id);

    return AuthUserState(
      mode: AuthMode.authenticated,
      userId: user.id,
      email: user.email,
      fullName: fullName.trim(),
    );
  }

  Future<AuthUserState> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final client = _requireSupabase();
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Invalid credentials');
    }

    await _migrateGuestIfNeeded(user.id);

    return AuthUserState(
      mode: AuthMode.authenticated,
      userId: user.id,
      email: user.email,
      fullName: user.userMetadata?['full_name'] as String?,
    );
  }

  Future<AuthUserState> signInWithGoogle() async {
    final client = _requireSupabase();
    final googleSignIn = GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId.isEmpty
          ? null
          : AppConfig.googleWebClientId,
    );
    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) {
      throw const AuthException('Google sign-in cancelled');
    }
    final googleAuth = await googleUser.authentication;
    final idToken = googleAuth.idToken;
    if (idToken == null) {
      throw const AuthException('Missing Google ID token');
    }

    final response = await client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: googleAuth.accessToken,
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Google authentication failed');
    }

    await client.from('profiles').upsert({
      'id': user.id,
      'full_name': googleUser.displayName ?? user.email ?? 'Daret User',
    });

    await _migrateGuestIfNeeded(user.id);

    return AuthUserState(
      mode: AuthMode.authenticated,
      userId: user.id,
      email: user.email,
      fullName: googleUser.displayName,
    );
  }

  Future<void> sendPasswordReset(String email) async {
    final client = _requireSupabase();
    await client.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> deleteAccount() async {
    final client = _supabase;
    if (client != null && client.auth.currentSession != null) {
      await client.rpc('delete_my_account');
      await client.auth.signOut();
    }
    await _localDb.clearAllLocalData();
    await _securityService.clearAllSecurityFlags();
  }

  Future<void> signOut() async {
    if (_supabase?.auth.currentSession != null) {
      await _supabase!.auth.signOut();
    }
    await _securityService.setGuestMode(false);
  }

  Future<void> _migrateGuestIfNeeded(String newUserId) async {
    final wasGuest = await _securityService.isGuestMode();
    if (wasGuest) {
      await _localDb.migrateGuestDataToUser(newUserId);
      await _securityService.setGuestMode(false);
    }
  }

  SupabaseClient _requireSupabase() {
    final client = _supabase;
    if (client == null) {
      throw StateError(
        'Supabase is not configured. Provide SUPABASE_URL and SUPABASE_ANON_KEY.',
      );
    }
    return client;
  }
}
