import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../modules/auth/controllers/auth_controller.dart';
import '../../routes/app_pages.dart';
import 'security_service.dart';

/// Shows the PIN/biometric lock again when the app comes back from the
/// background after [relockAfter].
///
/// Short trips out of the app (camera, gallery, share sheet, Google sign-in)
/// don't re-lock, so a half-filled form isn't interrupted. The lock is pushed
/// on top of the current screen and popped on unlock, so the user lands back
/// where they were.
class AppLockGuard extends GetxService with WidgetsBindingObserver {
  static const relockAfter = Duration(minutes: 1);

  /// Route argument that tells the lock screen it was pushed on resume.
  static const resumeArgument = 'app_lock_resume';

  DateTime? _backgroundedAt;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `paused` = app fully in the background (home button, screen off).
    // `inactive` alone (notification shade, biometric dialog) doesn't count.
    if (state == AppLifecycleState.paused) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;

    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (backgroundedAt == null) return;

    final security = Get.find<SecurityService>();
    final authenticated = Get.isRegistered<AuthController>() &&
        Get.find<AuthController>().isAuthenticated.value;

    if (shouldRelock(
      away: DateTime.now().difference(backgroundedAt),
      lockEnabled: security.hasPin.value && security.isAppLockEnabled.value,
      authenticated: authenticated,
      currentRoute: Get.currentRoute,
    )) {
      Get.toNamed(Routes.APP_LOCK, arguments: resumeArgument);
    }
  }

  @visibleForTesting
  static bool shouldRelock({
    required Duration away,
    required bool lockEnabled,
    required bool authenticated,
    required String currentRoute,
  }) {
    if (away < relockAfter || !lockEnabled || !authenticated) return false;
    // Already locked, or still booting (splash routes to the lock itself).
    return currentRoute != Routes.APP_LOCK && currentRoute != Routes.SPLASH;
  }
}
