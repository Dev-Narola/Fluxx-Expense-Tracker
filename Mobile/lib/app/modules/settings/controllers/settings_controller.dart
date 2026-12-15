import 'package:flux/app/core/utils/legal_links.dart';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/repository/auth_repository.dart';
import '../../../core/services/security_service.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/services/sms_service.dart';
import '../../../routes/app_pages.dart';
import '../../auth/controllers/auth_controller.dart';

class SettingsController extends GetxController {
  SettingsController({
    required this.authController,
    required this.securityService,
    required this.settingsService,
  });

  final AuthController authController;
  final SecurityService securityService;
  final SettingsService settingsService;

  final isDarkMode = Get.isDarkMode.obs;
  final isExporting = false.obs;

  bool get isEmailAccount => authController.authProvider.value != 'google';

  RxBool get isAppLockEnabled => securityService.isAppLockEnabled;
  RxBool get isBiometricEnabled => securityService.isBiometricEnabled;
  RxBool get hasPin => securityService.hasPin;
  RxBool get isBiometricAvailable => securityService.isBiometricAvailable;

  /// From the installed build, not hard-coded.
  final appVersion = ''.obs;

  @override
  void onInit() {
    super.onInit();
    isDarkMode.value = Get.isDarkMode;
    PackageInfo.fromPlatform().then((i) => appVersion.value = 'v${i.version} (${i.buildNumber})');
    securityService.refreshBiometricAvailability();
    if (authController.lowBalanceThreshold.value == null) authController.fetchUserProfile();
  }

  // -- Auto-lock (B4) --

  Future<void> pickAutoLock() async {
    final current = securityService.autoLockMinutes.value;
    final picked = await Get.dialog<int>(SimpleDialog(
      title: const Text('Auto-lock after'),
      children: [
        for (final minutes in SecurityService.autoLockChoices)
          ListTile(
            leading: Icon(
              minutes == current ? Icons.radio_button_checked : Icons.radio_button_unchecked,
            ),
            title: Text('$minutes minute${minutes == 1 ? '' : 's'}'),
            onTap: () => Get.back(result: minutes),
          ),
      ],
    ));
    if (picked != null) await securityService.setAutoLockMinutes(picked);
  }

  // -- Low-balance alert (C1) --

  String get lowBalanceLabel {
    final value = authController.lowBalanceThreshold.value;
    if (value == null) return '...';
    return '${settingsService.symbol}${NumberFormat('#,##0').format(value)}';
  }

  Future<void> editLowBalance() async {
    final field = TextEditingController(
      text: authController.lowBalanceThreshold.value?.toStringAsFixed(0) ?? '',
    );
    final value = await Get.dialog<double>(AlertDialog(
      scrollable: true,
      title: const Text('Low balance alert'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Get a notification, at most once a day, when your balance falls below:'),
          const SizedBox(height: 12),
          TextField(
            controller: field,
            autofocus: true,
            enableInteractiveSelection: false, // S2: no copy/paste of amounts
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(prefixText: settingsService.symbol),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(field.text.trim());
            if (amount == null || amount < 0) {
              Get.snackbar('Low balance alert', 'Enter an amount of 0 or more.');
              return;
            }
            Get.back(result: amount);
          },
          child: const Text('Save'),
        ),
      ],
    ));
    if (value == null) return;
    try {
      await Get.find<AuthRepository>().updateProfile(lowBalanceThreshold: value);
      authController.lowBalanceThreshold.value = value;
      Get.snackbar('Saved', 'You will be alerted below $lowBalanceLabel.');
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not save the limit.'));
    }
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
    final name = securityService.biometricName;
    if (!isAvailable) {
      Get.snackbar(
        '$name Unavailable',
        'No ${name.toLowerCase()} set up on this device. Please enroll in device Settings.',
      );
      return;
    }

    final authenticated = await securityService.authenticateWithBiometric(
      localizedReason: 'Authenticate to enable $name login',
    );
    if (!authenticated) {
      Get.snackbar(
        '$name Not Enabled',
        '$name verification was cancelled or failed.',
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

  Future<void> openLegal(String envKey) => openLegalPage(privacy: envKey == 'PRIVACY_POLICY_URL');

  /// Downloads a JSON copy of all account data and opens the share sheet.
  Future<void> exportAllData() async {
    if (isExporting.value) return;
    isExporting.value = true;
    try {
      final response = await Get.find<Dio>().get('/v1/auth/export-data');
      final dir = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      final file = File('${dir.path}/flux-data-$stamp.json');
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(response.data));
      await Share.shareXFiles([XFile(file.path)], subject: 'My Flux data export');
    } catch (error) {
      Get.snackbar('Export Failed', authController.errorMessage(error));
    } finally {
      isExporting.value = false;
    }
  }

  Future<void> confirmDeleteAccount() async {
    final passwordController = TextEditingController();
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your account, wallets, expenses, subscriptions '
              'and borrow/lend records. This cannot be undone.',
            ),
            if (isEmailAccount) ...[
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Get.back(result: true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    final password = passwordController.text;
    if (confirmed != true) return;
    await authController.deleteAccount(password: isEmailAccount ? password : null);
  }

  SmsService? get smsService => Get.isRegistered<SmsService>() ? Get.find<SmsService>() : null;

  Future<void> setReadBankSms(bool on) async {
    await smsService?.setUserEnabled(on);
    if (!on) {
      Get.snackbar('Bank SMS', 'Flux no longer reads your SMS. You can also remove the SMS permission in your phone\'s settings.');
    }
  }

  Future<void> updateCurrency(String symbol, String code) async {
    await settingsService.setCurrency(symbol, code);
    await authController.saveCurrency(code);
  }

  void logout() {
    authController.logout();
  }
}
