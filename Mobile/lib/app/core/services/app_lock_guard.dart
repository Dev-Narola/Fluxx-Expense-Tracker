import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../modules/app_lock/controllers/app_lock_controller.dart';
import '../../modules/auth/controllers/auth_controller.dart';
import '../../modules/change_pin/controllers/change_pin_controller.dart';
import '../../routes/app_pages.dart';
import 'security_service.dart';

/// Shows the PIN/biometric lock again after the auto-lock time (B4): either in
/// the background, or open but untouched.
///
/// Short trips out of the app (camera, gallery, share sheet, Google sign-in)
/// don't re-lock, so a half-filled form isn't interrupted. The lock is pushed
/// on top of the current screen and popped on unlock, so the user lands back
/// where they were.
class AppLockGuard extends GetxService with WidgetsBindingObserver {
  static AppLockGuard get to => Get.find<AppLockGuard>();

  /// Route argument that tells the lock screen it was pushed on resume.
  static const resumeArgument = 'app_lock_resume';
  static const _idleCheckEvery = Duration(seconds: 15);

  DateTime? _backgroundedAt;
  DateTime _lastTouch = DateTime.now();
  Timer? _idleTimer;

  Duration get relockAfter =>
      Duration(minutes: Get.find<SecurityService>().autoLockMinutes.value);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _idleTimer = Timer.periodic(_idleCheckEvery, (_) => _checkIdle());
  }

  @override
  void onClose() {
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  /// Any tap on the screen counts as activity (wired in main.dart).
  void touch() => _lastTouch = DateTime.now();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `paused` = app fully in the background (home button, screen off).
    // `inactive` alone (notification shade, biometric dialog) doesn't count.
    if (state == AppLifecycleState.paused) {
      _backgroundedAt ??= DateTime.now();
      _clearTypedPins();
      return;
    }
    if (state != AppLifecycleState.resumed) return;

    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    touch();
    if (backgroundedAt == null) return;
    _lockIf(DateTime.now().difference(backgroundedAt));
  }

  void _checkIdle() {
    // While in the background, the resume check handles it.
    if (_backgroundedAt != null) return;
    _lockIf(DateTime.now().difference(_lastTouch));
  }

  void _lockIf(Duration away) {
    final security = Get.find<SecurityService>();
    final authenticated = Get.isRegistered<AuthController>() &&
        Get.find<AuthController>().isAuthenticated.value;

    if (shouldRelock(
      away: away,
      relockAfter: relockAfter,
      lockEnabled: security.hasPin.value && security.isAppLockEnabled.value,
      authenticated: authenticated,
      currentRoute: Get.currentRoute,
    )) {
      touch();
      Get.toNamed(Routes.APP_LOCK, arguments: resumeArgument);
    }
  }

  /// A half-typed PIN shouldn't survive a trip to the background (S7).
  void _clearTypedPins() {
    if (Get.isRegistered<AppLockController>()) {
      Get.find<AppLockController>().clearSensitiveInput();
    }
    if (Get.isRegistered<ChangePinController>()) {
      Get.find<ChangePinController>().clearSensitiveInput();
    }
  }

  @visibleForTesting
  static bool shouldRelock({
    required Duration away,
    required Duration relockAfter,
    required bool lockEnabled,
    required bool authenticated,
    required String currentRoute,
  }) {
    if (away < relockAfter || !lockEnabled || !authenticated) return false;
    return !_neverLockOver.contains(currentRoute);
  }

  /// Already locked, still booting (splash routes to the lock itself), or in the
  /// middle of sign-up, where the PIN was only just chosen.
  static const _neverLockOver = {
    Routes.APP_LOCK,
    Routes.SPLASH,
    Routes.PIN_SETUP,
    Routes.BIOMETRIC_SETUP,
    Routes.BALANCE_SETUP,
  };
}
