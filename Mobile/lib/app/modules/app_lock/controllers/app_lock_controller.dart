import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/services/connectivity_service.dart';
import 'package:flux/app/core/services/notification_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/core/utils/pin_hash.dart';
import 'package:flux/repository/auth_repository.dart';
import '../../../core/services/app_lock_guard.dart';
import '../../../core/services/security_service.dart';
import '../../../routes/app_pages.dart';
import '../../auth/controllers/auth_controller.dart';

class AppLockController extends GetxController {
  int get pinLength => securityService.pinLength.value;

  final input = ''.obs;
  final hasError = false.obs;
  final errorMessage = ''.obs;
  final isLockedOut = false.obs;
  final lockoutSeconds = 0.obs;
  final shakeTrigger = 0.obs;
  final isLoading = false.obs;

  final SecurityService securityService = Get.find<SecurityService>();
  final AuthController authController = Get.find<AuthController>();
  final AuthRepository authRepository = Get.find<AuthRepository>();

  /// True when [AppLockGuard] pushed this screen over another one on resume.
  final bool isResumeLock = Get.arguments == AppLockGuard.resumeArgument;

  bool get isPinLocked => securityService.pinLocked.value;

  Timer? _lockoutTimer;
  bool _hasTriedBiometric = false;

  bool get _online =>
      !Get.isRegistered<ConnectivityService>() || Get.find<ConnectivityService>().isConnected.value;

  @override
  void onInit() {
    super.onInit();
    // A cooldown started before the app was closed still applies.
    final left = securityService.cooldownSecondsLeft;
    if (left > 0) _startLockoutTimer(left);
    if (isPinLocked) _showLockedMessage();
  }

  @override
  void onReady() {
    super.onReady();
    _tryBiometric();
  }

  void onKeyPress(String digit) {
    if (isPinLocked || isLockedOut.value || input.value.length >= pinLength || isLoading.value) {
      return;
    }

    hasError.value = false;
    errorMessage.value = '';
    input.value += digit;

    if (input.value.length == pinLength) {
      _verifyPin();
    }
  }

  void onBackspace() {
    if (isLockedOut.value || input.value.isEmpty || isLoading.value) {
      return;
    }

    hasError.value = false;
    errorMessage.value = '';
    input.value = input.value.substring(0, input.value.length - 1);
  }

  /// Called when the app goes to the background (S7).
  void clearSensitiveInput() => input.value = '';

  Future<void> authenticateWithBiometric() async {
    await _tryBiometric(force: true);
  }

  Future<void> _tryBiometric({bool force = false}) async {
    if (!force && _hasTriedBiometric) return;
    // A locked PIN can only be unlocked with the emailed code.
    if (!securityService.isBiometricEnabled.value || isPinLocked) return;

    _hasTriedBiometric = true;
    final authenticated = await securityService.authenticateWithBiometric();
    if (authenticated) _unlockSoon();
  }

  bool _unlocking = false;

  /// Success feedback (spinner) for a moment, then leave: the delay was asked for earlier.
  void _unlockSoon() {
    _unlocking = true;
    isLoading.value = true;
    Future.delayed(const Duration(milliseconds: 1500), _unlock);
  }

  /// Cold start → Dashboard. Resume → back to the screen under the lock.
  void _unlock() {
    if (isResumeLock) {
      // Not Get.back(): with a snackbar open it closes the snackbar instead.
      Get.until((route) => route.settings.name != Routes.APP_LOCK);
    } else {
      Get.offAllNamed(Routes.DASHBOARD);
    }
    // A notification tapped while the app was closed opens only after the PIN (I2).
    if (Get.isRegistered<NotificationService>()) {
      Get.find<NotificationService>().openPendingTap();
    }
  }

  Future<void> _verifyPin() async {
    final pin = input.value;
    isLoading.value = true;
    try {
      if (_online) {
        await _verifyWithServer(pin);
      } else {
        await _verifyOffline(pin);
      }
    } finally {
      if (!isClosed && !_unlocking) isLoading.value = false;
    }
  }

  /// The server counts wrong PINs: 401 wrong, 429 wait, 423 locked (B2).
  Future<void> _verifyWithServer(String pin) async {
    try {
      await authRepository.verifyPin(pin);
      await securityService.savePin(pin); // keep the phone's copy in step
      await securityService.resetLocalFailures();
      _unlockSoon();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401) {
        _wrongPin(apiErrorMessage(e, fallback: 'Incorrect PIN'));
      } else if (status == 429) {
        final retry = int.tryParse(e.response?.headers.value('retry-after') ?? '') ??
            PinLockoutRules.cooldown.inSeconds;
        await securityService.startCooldown(retry);
        _wrongPin(apiErrorMessage(e, fallback: 'Too many attempts.'));
        _startLockoutTimer(retry);
      } else if (status == 423) {
        await securityService.setPinLocked(true);
        _wrongPin('PIN locked');
        _showLockedMessage();
      } else if (status == 400) {
        // The server has no PIN yet (older account): check on the phone and upload it.
        if (await securityService.verifyPin(pin)) {
          try {
            await authRepository.setupPin(pin);
          } catch (_) {}
          _unlockSoon();
        } else {
          await _verifyOffline(pin);
        }
      } else if (e.response == null) {
        await _verifyOffline(pin);
      } else {
        _wrongPin(apiErrorMessage(e, fallback: 'Could not check the PIN. Try again.'));
      }
    }
  }

  Future<void> _verifyOffline(String pin) async {
    if (await securityService.verifyPin(pin)) {
      await securityService.resetLocalFailures();
      _unlockSoon();
      return;
    }
    final outcome = await securityService.recordLocalFailure();
    switch (outcome) {
      case PinFailureOutcome.tryAgain:
        final left = PinLockoutRules.attemptsLeftInRound(securityService.localFailedAttempts);
        _wrongPin('Incorrect PIN. $left attempt(s) left before a short wait.');
      case PinFailureOutcome.cooldown:
        _wrongPin('Too many attempts.');
        _startLockoutTimer(PinLockoutRules.cooldown.inSeconds);
      case PinFailureOutcome.locked:
        _wrongPin('PIN locked');
        _showLockedMessage();
    }
  }

  void _wrongPin(String message) {
    hasError.value = true;
    errorMessage.value = message;
    shakeTrigger.value += 1;
    input.value = '';
  }

  void _showLockedMessage() {
    hasError.value = true;
    errorMessage.value = 'PIN locked after too many attempts. Tap Forgot PIN to reset it.';
  }

  void _startLockoutTimer(int seconds) {
    _lockoutTimer?.cancel();
    isLockedOut.value = true;
    lockoutSeconds.value = seconds;

    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (lockoutSeconds.value <= 1) {
        timer.cancel();
        isLockedOut.value = false;
        lockoutSeconds.value = 0;
        hasError.value = false;
        errorMessage.value = '';
        return;
      }
      lockoutSeconds.value -= 1;
    });
  }

  // ── Forgot PIN (B3) ──────────────────────────────────────────────────────

  /// Emails a code and resets the PIN without signing out. Offline, signing out
  /// and back in is the only way.
  Future<void> forgotPin() async {
    if (!_online) {
      final signOut = await Get.dialog<bool>(AlertDialog(
        title: const Text('No connection'),
        content: const Text(
          'Resetting the PIN needs a code sent to your email. Connect to the internet and try again, '
          'or sign out and sign back in.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          TextButton(onPressed: () => Get.back(result: true), child: const Text('Sign out')),
        ],
      ));
      if (signOut == true) {
        await securityService.resetSecurity();
        await authController.clearSession(navigateToLogin: true);
      }
      return;
    }

    try {
      await authRepository.forgotPin();
    } catch (e) {
      Get.snackbar('Forgot PIN', apiErrorMessage(e, fallback: 'Could not send the code.'));
      return;
    }
    await Get.dialog<void>(_ResetPinDialog(controller: this), barrierDismissible: false);
  }

  /// Returns an error message, or null when the PIN was reset and the app unlocked.
  Future<String?> resetPin(String otp, String newPin) async {
    if (!RegExp(r'^\d{4}$|^\d{6}$').hasMatch(newPin)) return 'The PIN must be 4 or 6 digits.';
    try {
      await authRepository.resetPin(otp: otp.trim(), pin: newPin);
    } catch (e) {
      return apiErrorMessage(e, fallback: 'Could not reset the PIN.');
    }
    await securityService.savePin(newPin);
    await securityService.setPinLocked(false);
    _lockoutTimer?.cancel();
    isLockedOut.value = false;
    hasError.value = false;
    errorMessage.value = '';
    Get.back(); // close the dialog
    Get.snackbar('PIN reset', 'Your new PIN is ready.');
    _unlock();
    return null;
  }

  @override
  void onClose() {
    _lockoutTimer?.cancel();
    super.onClose();
  }
}

class _ResetPinDialog extends StatefulWidget {
  const _ResetPinDialog({required this.controller});

  final AppLockController controller;

  @override
  State<_ResetPinDialog> createState() => _ResetPinDialogState();
}

class _ResetPinDialogState extends State<_ResetPinDialog> {
  final _otp = TextEditingController();
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _otp.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.controller.resetPin(_otp.text, _pin.text);
    if (mounted && error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Reset your PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('We emailed you a 6-digit code.'),
          const SizedBox(height: 12),
          TextField(
            controller: _otp,
            enableInteractiveSelection: false, // S2: no copy/paste of amounts
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'Code from email', counterText: ''),
          ),
          TextField(
            controller: _pin,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            enableInteractiveSelection: false,
            decoration: const InputDecoration(labelText: 'New PIN (4 or 6 digits)', counterText: ''),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Reset PIN'),
        ),
      ],
    );
  }
}
