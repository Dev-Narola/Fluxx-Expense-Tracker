import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/security_service.dart';
import '../../../routes/app_pages.dart';
import '../../auth/controllers/auth_controller.dart';

class SettingsController extends GetxController {
  SettingsController({
    required this.authController,
    required this.securityService,
  });

  final AuthController authController;
  final SecurityService securityService;

  final isDarkMode = Get.isDarkMode.obs;
  final pushNotifications = true.obs;
  final emailAlerts = true.obs;

  RxBool get isAppLockEnabled => securityService.isAppLockEnabled;
  RxBool get isBiometricEnabled => securityService.isBiometricEnabled;
  RxBool get hasPin => securityService.hasPin;
  RxBool get isBiometricAvailable => securityService.isBiometricAvailable;

  @override
  void onInit() {
    super.onInit();
    isDarkMode.value = Get.isDarkMode;
    securityService.refreshBiometricAvailability();
  }

  void toggleTheme(bool value) {
    isDarkMode.value = value;
    Get.changeThemeMode(value ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> toggleAppLock(bool value) async {
    if (!value) {
      final shouldDisable = await Get.dialog<bool>(
        AlertDialog(
          title: const Text('Disable app lock?'),
          content: const Text(
            'Turning off app lock will disable PIN and biometric protection. Continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );

      if (shouldDisable != true) {
        return;
      }

      await securityService.setBiometric(false);
      await securityService.setAppLock(false);
      return;
    }

    if (!securityService.hasPin.value) {
      await Get.toNamed(
        Routes.CHANGE_PIN,
        arguments: {
          'skipCurrentPin': true,
          'enableAppLockOnSuccess': true,
          'successMessage': 'PIN created successfully',
        },
      );
      return;
    }

    await securityService.setAppLock(true);
  }

  Future<void> toggleBiometric(bool value) async {
    if (!securityService.isAppLockEnabled.value) {
      return;
    }

    if (!value) {
      await securityService.setBiometric(false);
      return;
    }

    final isAvailable = await securityService.refreshBiometricAvailability();
    if (!isAvailable) {
      Get.snackbar(
        'Biometric Unavailable',
        'No biometric set up on this device. Please enroll in device Settings.',
      );
      return;
    }

    final authenticated = await securityService.authenticateWithBiometric(
      localizedReason: 'Authenticate to enable biometric login',
    );
    if (!authenticated) {
      Get.snackbar(
        'Biometric Not Enabled',
        'Biometric verification was cancelled or failed.',
      );
      return;
    }

    await securityService.setBiometric(true);
  }

  void openChangePin() {
    if (!securityService.isAppLockEnabled.value) {
      return;
    }

    Get.toNamed(Routes.CHANGE_PIN);
  }

  void togglePushNotifications(bool value) {
    pushNotifications.value = value;
  }

  void toggleEmailAlerts(bool value) {
    emailAlerts.value = value;
  }

  void logout() {
    authController.logout();
  }
}
