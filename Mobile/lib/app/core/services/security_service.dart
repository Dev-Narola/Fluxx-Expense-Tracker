import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flux/app/core/services/hive_crypto.dart';
import 'package:flux/app/core/utils/pin_hash.dart';

class SecurityService extends GetxService {
  static const _boxName = 'security_box';
  static const _appLockKey = 'app_lock_enabled';
  static const _biometricKey = 'biometric_enabled';
  static const _hasPinKey = 'has_pin';
  static const _pinHashKey = 'pin_hash';
  static const _pinLengthKey = 'pin_length';
  static const _autoLockKey = 'auto_lock_minutes';
  static const _failedAttemptsKey = 'pin_failed_attempts';
  static const _cooldownUntilKey = 'pin_cooldown_until_ms';
  static const _pinLockedKey = 'pin_locked';

  /// Choices offered in Settings → Security (B4).
  static const autoLockChoices = [1, 5, 15];

  final isAppLockEnabled = true.obs;
  final isBiometricEnabled = true.obs;
  final hasPin = false.obs;
  final pinLength = 4.obs;
  final isBiometricAvailable = false.obs;
  final autoLockMinutes = 1.obs;
  /// Locked after too many wrong PINs; only an emailed code unlocks it (B2, B3).
  final pinLocked = false.obs;
  final biometricType = Rxn<BiometricType>();

  String get biometricName {
    if (biometricType.value == BiometricType.face) {
      return 'Face ID';
    } else if (biometricType.value == BiometricType.fingerprint) {
      return 'Fingerprint';
    } else if (biometricType.value == BiometricType.iris) {
      return 'Iris ID';
    }
    return 'Biometric';
  }

  IconData get biometricIcon {
    if (biometricType.value == BiometricType.face) {
      return Icons.face_unlock_rounded;
    } else if (biometricType.value == BiometricType.fingerprint) {
      return Icons.fingerprint_rounded;
    } else if (biometricType.value == BiometricType.iris) {
      return Icons.remove_red_eye_rounded;
    }
    return Icons.fingerprint_rounded;
  }

  late final Box<dynamic> _box;

  Future<SecurityService> init() async {
    _box = await Hive.openBox<dynamic>(_boxName, encryptionCipher: hiveCipher);

    final storedPinHash = _box.get(_pinHashKey) as String?;

    isAppLockEnabled.value =
        _box.get(_appLockKey, defaultValue: true) as bool? ?? true;
    isBiometricEnabled.value =
        _box.get(_biometricKey, defaultValue: true) as bool? ?? true;
    hasPin.value =
        _box.get(
              _hasPinKey,
              defaultValue: storedPinHash != null && storedPinHash.isNotEmpty,
            )
            as bool? ??
        false;

    // Default to 4
    pinLength.value = _box.get(_pinLengthKey, defaultValue: 4) as int? ?? 4;
    autoLockMinutes.value = _box.get(_autoLockKey, defaultValue: 1) as int? ?? 1;
    pinLocked.value = _box.get(_pinLockedKey, defaultValue: false) as bool? ?? false;

    if (storedPinHash == null || storedPinHash.isEmpty) {
      hasPin.value = false;
    }

    await _persistDefaultsIfNeeded(storedPinHash);

    final biometricAvailable = await refreshBiometricAvailability();
    if (!biometricAvailable && isBiometricEnabled.value) {
      await setBiometric(false);
    }

    return this;
  }

  Future<void> _persistDefaultsIfNeeded(String? storedPinHash) async {
    if (!_box.containsKey(_appLockKey)) {
      await _box.put(_appLockKey, isAppLockEnabled.value);
    }
    if (!_box.containsKey(_biometricKey)) {
      await _box.put(_biometricKey, isBiometricEnabled.value);
    }
    if (!_box.containsKey(_hasPinKey)) {
      await _box.put(
        _hasPinKey,
        storedPinHash != null && storedPinHash.isNotEmpty,
      );
    }
  }

  Future<void> savePin(String pin) async {
    // 100,000 rounds take a moment, so keep them off the UI thread.
    final encoded = await Isolate.run(() => encodePin(pin));
    await _box.put(_pinHashKey, encoded);
    await _box.put(_pinLengthKey, pin.length);
    await _box.put(_hasPinKey, true);
    pinLength.value = pin.length;
    hasPin.value = true;
  }

  Future<bool> verifyPin(String pin) async {
    final stored = _box.get(_pinHashKey) as String?;
    if (stored == null) return false;
    final ok = await Isolate.run(() => verifyStoredPin(stored, pin));
    if (ok && isLegacyPinHash(stored)) await savePin(pin); // upgrade older installs
    return ok;
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    await _box.put(_autoLockKey, minutes);
    autoLockMinutes.value = minutes;
  }

  // ── Offline lockout state, kept so restarting the app doesn't reset it ──

  int get localFailedAttempts => _box.get(_failedAttemptsKey, defaultValue: 0) as int? ?? 0;

  /// Seconds left in a cooldown that survives restarts, or 0.
  int get cooldownSecondsLeft {
    final until = _box.get(_cooldownUntilKey) as int?;
    if (until == null) return 0;
    final left = (until - DateTime.now().millisecondsSinceEpoch) / 1000;
    return left > 0 ? left.ceil() : 0;
  }

  Future<PinFailureOutcome> recordLocalFailure() async {
    final attempts = localFailedAttempts + 1;
    await _box.put(_failedAttemptsKey, attempts);
    final outcome = PinLockoutRules.afterFailure(attempts);
    if (outcome == PinFailureOutcome.cooldown) {
      await startCooldown(PinLockoutRules.cooldown.inSeconds);
    } else if (outcome == PinFailureOutcome.locked) {
      await setPinLocked(true);
    }
    return outcome;
  }

  Future<void> startCooldown(int seconds) => _box.put(
      _cooldownUntilKey, DateTime.now().millisecondsSinceEpoch + seconds * 1000);

  Future<void> resetLocalFailures() async {
    await _box.put(_failedAttemptsKey, 0);
    await _box.delete(_cooldownUntilKey);
  }

  Future<void> setPinLocked(bool value) async {
    await _box.put(_pinLockedKey, value);
    pinLocked.value = value;
    if (!value) await resetLocalFailures();
  }

  Future<void> setAppLock(bool value) async {
    await _box.put(_appLockKey, value);
    isAppLockEnabled.value = value;
  }

  Future<void> setBiometric(bool value) async {
    await _box.put(_biometricKey, value);
    isBiometricEnabled.value = value;
  }

  Future<void> clearPin() async {
    await _box.delete(_pinHashKey);
    await _box.put(_hasPinKey, false);
    hasPin.value = false;
    await setPinLocked(false);
  }

  Future<void> resetSecurity() async {
    await clearPin();
    await setBiometric(false);
    await setAppLock(false);
  }

  Future<bool> refreshBiometricAvailability() async {
    final auth = LocalAuthentication();

    try {
      final canCheck = await auth.canCheckBiometrics;
      final isSupported = await auth.isDeviceSupported();
      final availableBiometrics = await auth.getAvailableBiometrics();
      final available =
          canCheck && isSupported && availableBiometrics.isNotEmpty;
      isBiometricAvailable.value = available;

      if (available) {
        if (availableBiometrics.contains(BiometricType.face)) {
          biometricType.value = BiometricType.face;
        } else if (availableBiometrics.contains(BiometricType.fingerprint)) {
          biometricType.value = BiometricType.fingerprint;
        } else if (availableBiometrics.contains(BiometricType.iris)) {
          biometricType.value = BiometricType.iris;
        } else {
          biometricType.value = null;
        }
      } else {
        biometricType.value = null;
      }

      return available;
    } on PlatformException {
      isBiometricAvailable.value = false;
      biometricType.value = null;
      return false;
    }
  }

  Future<bool> authenticateWithBiometric({
    String localizedReason = 'Authenticate to access the app',
  }) async {
    final auth = LocalAuthentication();
    final isAvailable = await refreshBiometricAvailability();
    if (!isAvailable) {
      return false;
    }

    try {
      return await auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException {
      return false;
    }
  }
}
