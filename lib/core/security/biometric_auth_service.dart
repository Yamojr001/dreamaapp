import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class BiometricCapability {
  const BiometricCapability({
    required this.hardwareSupported,
    required this.enrolled,
    this.hasFace = false,
    this.hasFingerprint = false,
  });

  static const unavailable = BiometricCapability(
    hardwareSupported: false,
    enrolled: false,
  );

  final bool hardwareSupported;
  final bool enrolled;
  final bool hasFace;
  final bool hasFingerprint;

  /// True only when biometric hardware exists AND the user has enrolled biometrics on this device.
  bool get isReady => hardwareSupported && enrolled;
}

abstract class BiometricAuthService {
  Future<BiometricCapability> checkCapability();
  Future<bool> authenticate({required String reason});
}

class LocalAuthBiometricService implements BiometricAuthService {
  LocalAuthBiometricService({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<BiometricCapability> checkCapability() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      if (!canCheck || !supported) {
        return BiometricCapability.unavailable;
      }
      final enrolledList = await _auth.getAvailableBiometrics();
      if (enrolledList.isEmpty) {
        return const BiometricCapability(
          hardwareSupported: true,
          enrolled: false,
        );
      }
      return BiometricCapability(
        hardwareSupported: true,
        enrolled: true,
        hasFace: enrolledList.contains(BiometricType.face),
        hasFingerprint: enrolledList.contains(BiometricType.fingerprint) ||
            enrolledList.contains(BiometricType.strong) ||
            enrolledList.contains(BiometricType.weak),
      );
    } on PlatformException {
      return BiometricCapability.unavailable;
    } catch (_) {
      return BiometricCapability.unavailable;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        sensitiveTransaction: true,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
