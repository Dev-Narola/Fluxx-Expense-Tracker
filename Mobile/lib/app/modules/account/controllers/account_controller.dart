import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/notification_api_service.dart';
import '../../../core/utils/validators.dart';
import '../../../routes/app_pages.dart';
import '../../auth/controllers/auth_controller.dart';

/// Forgot/reset password, change password and notification preferences.
class AccountController extends GetxController {
  AccountController({required this.authController, required this.notificationApi});

  final AuthController authController;
  final NotificationApiService notificationApi;

  final isLoading = false.obs;
  final otpSent = false.obs;
  final prefs = <String, dynamic>{}.obs;

  final emailController = TextEditingController();
  final otpController = TextEditingController();
  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    emailController.text = authController.userEmail.value;
  }

  @override
  void onClose() {
    emailController.dispose();
    otpController.dispose();
    currentPasswordController.dispose();
    newPasswordController.dispose();
    super.onClose();
  }

  Future<void> _run(Future<void> Function() action, String failTitle) async {
    isLoading.value = true;
    try {
      await action();
    } catch (error) {
      Get.snackbar(failTitle, authController.errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> sendResetOtp() async {
    final email = emailController.text.trim();
    if (!GetUtils.isEmail(email)) {
      Get.snackbar('Error', 'Please enter a valid email address');
      return;
    }
    await _run(() async {
      await authController.repository.forgotPassword(email);
      otpSent.value = true;
      Get.snackbar('Code Sent', 'If $email is registered, a reset code is on its way.');
    }, 'Request Failed');
  }

  Future<void> resetPassword() async {
    final otp = otpController.text.trim();
    final password = newPasswordController.text;
    if (otp.length != 6) {
      Get.snackbar('Error', 'Enter the 6-digit code from your email');
      return;
    }
    final error = passwordError(password);
    if (error != null) {
      Get.snackbar('Error', error);
      return;
    }
    await _run(() async {
      await authController.repository.resetPassword(emailController.text.trim(), otp, password);
      Get.offAllNamed(Routes.LOGIN);
      Get.snackbar('Password Reset', 'Sign in with your new password.');
    }, 'Reset Failed');
  }

  Future<void> changePassword() async {
    final error = passwordError(newPasswordController.text);
    if (error != null) {
      Get.snackbar('Error', error);
      return;
    }
    await _run(() async {
      await authController.repository.changePassword(
        currentPasswordController.text,
        newPasswordController.text,
      );
      Get.back();
      Get.snackbar('Success', 'Password updated');
    }, 'Change Failed');
  }

  Future<void> loadPreferences() async {
    await _run(() async {
      prefs.assignAll(await notificationApi.getPreferences());
    }, 'Could not load preferences');
  }

  Future<void> setPreference(String key, dynamic value) async {
    final previous = prefs[key];
    prefs[key] = value;
    try {
      await notificationApi.updatePreferences(Map<String, dynamic>.from(prefs));
    } catch (error) {
      prefs[key] = previous;
      Get.snackbar('Update Failed', authController.errorMessage(error));
    }
  }
}
