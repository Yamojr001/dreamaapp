import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import '../models/api_models.dart';
import 'dreama_crypto.dart';

class PinVerifyResult {
  const PinVerifyResult({
    required this.ok,
    required this.lockedOut,
    required this.remainingAttempts,
  });

  final bool ok;
  final bool lockedOut;
  final int remainingAttempts;
}

class PersistedDeviceAuth {
  const PersistedDeviceAuth({
    required this.session,
    required this.hasPin,
    this.biometricEnabled = false,
  });

  final AuthSession session;
  final bool hasPin;
  final bool biometricEnabled;
}

/// Persists device login session, biometric preference, and salted SHA-256 quick re-login PIN in [DreamaKeyStore].
/// Never stores a plaintext PIN; locks out after 5 failed attempts and requires full re-login.
class DevicePinAuthStore {
  DevicePinAuthStore(this._keyStore);

  static const _tokenKey = 'dreama_persisted_token_v1';
  static const _userKey = 'dreama_persisted_user_v1';
  static const _pinSaltKey = 'dreama_device_pin_salt_v1';
  static const _pinHashKey = 'dreama_device_pin_hash_v1';
  static const _pinAttemptsKey = 'dreama_device_pin_attempts_v1';
  static const _biometricEnabledKey = 'dreama_biometric_enabled_v1';
  static const int maxAttempts = 5;

  final DreamaKeyStore _keyStore;
  static final _sha256 = Sha256();

  Future<void> saveSession(AuthSession session) async {
    await _keyStore.write(_tokenKey, session.token);
    await _keyStore.write(_userKey, jsonEncode(session.user.toJson()));
  }

  Future<void> updateUser(UserProfile user) async {
    await _keyStore.write(_userKey, jsonEncode(user.toJson()));
  }

  Future<PersistedDeviceAuth?> loadPersistedAuth() async {
    final token = await _keyStore.read(_tokenKey);
    final userRaw = await _keyStore.read(_userKey);
    if (token == null || token.isEmpty || userRaw == null || userRaw.isEmpty) {
      return null;
    }
    try {
      final map = jsonDecode(userRaw) as Map<String, dynamic>;
      final user = UserProfile.fromJson(map);
      final pinHash = await _keyStore.read(_pinHashKey);
      final bio = (await _keyStore.read(_biometricEnabledKey)) == 'true';
      return PersistedDeviceAuth(
        session: AuthSession(token: token, user: user),
        hasPin: pinHash != null && pinHash.isNotEmpty,
        biometricEnabled: bio,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasPin() async {
    final hash = await _keyStore.read(_pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<bool> isBiometricEnabled() async {
    return (await _keyStore.read(_biometricEnabledKey)) == 'true';
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _keyStore.write(_biometricEnabledKey, enabled ? 'true' : 'false');
  }

  Future<void> setPin(String pin) async {
    final clean = pin.trim();
    if (!RegExp(r'^[0-9]{4,6}$').hasMatch(clean)) {
      throw const FormatException('PIN must be 4 to 6 digits.');
    }
    final rng = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final salt = base64Encode(saltBytes);
    final hash = await _hashPin(salt, clean);
    await _keyStore.write(_pinSaltKey, salt);
    await _keyStore.write(_pinHashKey, hash);
    await _keyStore.write(_pinAttemptsKey, '0');
  }

  Future<PinVerifyResult> verifyPin(String pin) async {
    final salt = await _keyStore.read(_pinSaltKey);
    final storedHash = await _keyStore.read(_pinHashKey);
    if (salt == null || storedHash == null) {
      return const PinVerifyResult(ok: false, lockedOut: false, remainingAttempts: 0);
    }

    final attempts = int.tryParse((await _keyStore.read(_pinAttemptsKey)) ?? '0') ?? 0;
    final candidate = await _hashPin(salt, pin.trim());
    if (candidate == storedHash) {
      await _keyStore.write(_pinAttemptsKey, '0');
      return const PinVerifyResult(ok: true, lockedOut: false, remainingAttempts: maxAttempts);
    }

    final nextAttempts = attempts + 1;
    if (nextAttempts >= maxAttempts) {
      await clearAll();
      return const PinVerifyResult(ok: false, lockedOut: true, remainingAttempts: 0);
    }

    await _keyStore.write(_pinAttemptsKey, nextAttempts.toString());
    return PinVerifyResult(
      ok: false,
      lockedOut: false,
      remainingAttempts: maxAttempts - nextAttempts,
    );
  }

  Future<void> clearPin() async {
    await _keyStore.delete(_pinSaltKey);
    await _keyStore.delete(_pinHashKey);
    await _keyStore.delete(_pinAttemptsKey);
  }

  Future<void> clearAll() async {
    await _keyStore.delete(_tokenKey);
    await _keyStore.delete(_userKey);
    await _keyStore.delete(_biometricEnabledKey);
    await clearPin();
  }

  Future<String> _hashPin(String salt, String pin) async {
    final digest = await _sha256.hash(utf8.encode('$salt:$pin'));
    return base64Encode(digest.bytes);
  }
}
