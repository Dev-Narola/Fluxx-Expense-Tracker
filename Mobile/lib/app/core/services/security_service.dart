import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:local_auth/local_auth.dart';

class SecurityService extends GetxService {
  static const _boxName = 'security_box';
  static const _appLockKey = 'app_lock_enabled';
  static const _biometricKey = 'biometric_enabled';
  static const _hasPinKey = 'has_pin';
  static const _pinHashKey = 'pin_hash';
  static const _pinLengthKey = 'pin_length';

  final isAppLockEnabled = true.obs;
  final isBiometricEnabled = true.obs;
  final hasPin = false.obs;
  final pinLength = 6.obs;
  final isBiometricAvailable = false.obs;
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
    _box = await Hive.openBox<dynamic>(_boxName);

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

    // Default to 6 to match the pin setup controller.
    pinLength.value = _box.get(_pinLengthKey, defaultValue: 6) as int? ?? 6;

    // Migration: if a PIN hash exists but the stored length is the old
    // incorrect default of 4, correct it to 6 and persist the fix.
    // PinSetupController always creates 6-digit PINs.
    if (storedPinHash != null && storedPinHash.isNotEmpty && pinLength.value == 4) {
      pinLength.value = 6;
      await _box.put(_pinLengthKey, 6);
    }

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
    await _box.put(_pinHashKey, _hashPin(pin));
    await _box.put(_pinLengthKey, pin.length);
    await _box.put(_hasPinKey, true);
    pinLength.value = pin.length;
    hasPin.value = true;
  }

  Future<bool> verifyPin(String pin) async {
    final storedHash = _box.get(_pinHashKey) as String?;
    return storedHash != null && storedHash == _hashPin(pin);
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

  String _hashPin(String pin) {
    return sha256.convert(utf8.encode(pin)).toString();
  }
}
