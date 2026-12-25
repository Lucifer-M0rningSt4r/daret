import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Handles biometric authentication and encrypted local preferences.
class BiometricSecurityService {
  BiometricSecurityService({
    LocalAuthentication? localAuth,
    FlutterSecureStorage? secureStorage,
  })  : _localAuth = localAuth ?? LocalAuthentication(),
        _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final LocalAuthentication _localAuth;
  final FlutterSecureStorage _secureStorage;

  static const _biometricEnabledKey = 'daret_biometric_enabled';
  static const _guestModeKey = 'daret_guest_mode';
  static const _guestUserIdKey = 'daret_guest_user_id';

  Future<bool> isDeviceSupported() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isBiometricLockEnabled() async {
    final val = await _secureStorage.read(key: _biometricEnabledKey);
    return val == 'true';
  }

  Future<void> setBiometricLockEnabled(bool enabled) async {
    await _secureStorage.write(
      key: _biometricEnabledKey,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<bool> authenticate({required String localizedReason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: localizedReason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> isGuestMode() async {
    return (await _secureStorage.read(key: _guestModeKey)) == 'true';
  }

  Future<void> setGuestMode(bool enabled, {String? guestId}) async {
    await _secureStorage.write(
      key: _guestModeKey,
      value: enabled ? 'true' : 'false',
    );
    if (guestId != null) {
      await _secureStorage.write(key: _guestUserIdKey, value: guestId);
    }
  }

  Future<String?> getGuestUserId() => _secureStorage.read(key: _guestUserIdKey);

  Future<void> clearAllSecurityFlags() async {
    await _secureStorage.delete(key: _biometricEnabledKey);
    await _secureStorage.delete(key: _guestModeKey);
    await _secureStorage.delete(key: _guestUserIdKey);
  }
}
