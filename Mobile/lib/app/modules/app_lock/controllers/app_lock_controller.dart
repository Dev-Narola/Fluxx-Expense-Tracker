import 'dart:async';

import 'package:get/get.dart';

import '../../../core/services/app_lock_guard.dart';
import '../../../core/services/security_service.dart';
import '../../../routes/app_pages.dart';
import '../../auth/controllers/auth_controller.dart';

class AppLockController extends GetxController {
  int get pinLength => securityService.pinLength.value;
  static const int maxAttempts = 5;
  static const int lockoutDurationSeconds = 30;

  final input = ''.obs;
  final hasError = false.obs;
  final errorMessage = ''.obs;
  final attempts = 0.obs;
  final isLockedOut = false.obs;
  final lockoutSeconds = 0.obs;
  final shakeTrigger = 0.obs;
  final isLoading = false.obs;

  final SecurityService securityService = Get.find<SecurityService>();
  final AuthController authController = Get.find<AuthController>();

  /// True when [AppLockGuard] pushed this screen over another one on resume.
  final bool isResumeLock = Get.arguments == AppLockGuard.resumeArgument;

  Timer? _lockoutTimer;
  bool _hasTriedBiometric = false;

  @override
  void onReady() {
    super.onReady();
    _tryBiometric();
  }

  void onKeyPress(String digit) {
    if (isLockedOut.value || input.value.length >= pinLength || isLoading.value) {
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

  Future<void> authenticateWithBiometric() async {
    await _tryBiometric(force: true);
  }

  Future<void> forgotPin() async {
    await securityService.resetSecurity();
    await authController.clearSession(navigateToLogin: true);
    Get.snackbar('Security Reset', 'Sign in again to set up app lock.');
  }

  Future<void> _tryBiometric({bool force = false}) async {
    if (!force && _hasTriedBiometric) {
      return;
    }
    if (!securityService.isBiometricEnabled.value) {
      return;
    }

    _hasTriedBiometric = true;
    final authenticated = await securityService.authenticateWithBiometric();
    if (authenticated) {
      attempts.value = 0;
      isLoading.value = true;
      
      // Add 1.5 second loading delay before navigation as requested
      Future.delayed(const Duration(milliseconds: 1500), _unlock);
    }
  }

  /// Cold start → Dashboard. Resume → back to the screen under the lock.
  void _unlock() {
    if (isResumeLock) {
      // Not Get.back(): with a snackbar open it closes the snackbar instead.
      Get.until((route) => route.settings.name != Routes.APP_LOCK);
    } else {
      Get.offAllNamed(Routes.DASHBOARD);
    }
  }

  Future<void> _verifyPin() async {
    final isValid = await securityService.verifyPin(input.value);
    if (isValid) {
      attempts.value = 0;
      hasError.value = false;
      errorMessage.value = '';
      isLoading.value = true;
      
      // Feedback to user before navigation
      // Add 1.5 second loading delay before navigation as requested
      Future.delayed(const Duration(milliseconds: 1500), _unlock);
      return;
    }

    attempts.value += 1;
    hasError.value = true;
    errorMessage.value = 'Incorrect PIN';
    shakeTrigger.value += 1;
    input.value = '';

    if (attempts.value >= maxAttempts) {
      _startLockoutTimer();
    }
  }

  void _startLockoutTimer() {
    _lockoutTimer?.cancel();
    isLockedOut.value = true;
    lockoutSeconds.value = lockoutDurationSeconds;
    errorMessage.value = 'Too many attempts. Try again in 30s';

    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (lockoutSeconds.value <= 1) {
        timer.cancel();
        isLockedOut.value = false;
        lockoutSeconds.value = 0;
        attempts.value = 0;
        hasError.value = false;
        errorMessage.value = '';
        return;
      }

      lockoutSeconds.value -= 1;
    });
  }

  @override
  void onClose() {
    _lockoutTimer?.cancel();
    super.onClose();
  }
}
