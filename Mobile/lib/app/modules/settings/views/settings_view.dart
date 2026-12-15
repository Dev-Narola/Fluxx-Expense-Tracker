import 'package:flux/app/core/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flux/app/core/services/remote_config_service.dart';
import 'package:flux/app/core/constants/currency_data.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/home_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/settings_controller.dart';

class SettingsScreen extends GetView<SettingsController> {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      child: Column(
        children: [
          const HomeAppBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileCard(isDark, controller),
                  const SizedBox(height: 32),
                  _buildSecuritySection(isDark),
                  const SizedBox(height: 24),
                  _buildSectionTitle('WALLET', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      _buildNavigationItem(
                        'Manage Wallets',
                        Icons.account_balance_wallet_outlined,
                        isDark,
                        onTap: () => Get.toNamed(Routes.WALLETS_OVERVIEW),
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'Category Management',
                        Icons.category_outlined,
                        isDark,
                        onTap: () => Get.toNamed(Routes.BUDGET),
                      ),
                      _buildDivider(isDark),
                      Obx(
                        () => _buildValueItem(
                          'Low balance alert',
                          controller.lowBalanceLabel,
                          Icons.notifications_active_outlined,
                          isDark,
                          onTap: controller.editLowBalance,
                        ),
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'Recurring Expenses',
                        Icons.repeat_rounded,
                        isDark,
                        onTap: () => Get.toNamed(Routes.RECURRING_EXPENSES),
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'SMS Templates',
                        Icons.sms_outlined,
                        isDark,
                        onTap: () => Get.toNamed(Routes.SMS_TEMPLATES),
                      ),
                      _buildDivider(isDark),
                      Obx(
                        () => ListTile(
                          onTap: () => _showCurrencyPicker(context, isDark),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: _buildLeadingIcon(
                            Icons.currency_exchange_rounded,
                            isDark,
                          ),
                          title: Text(
                            'Default Currency',
                            style: GoogleFonts.plusJakartaSans(
                              color: isDark
                                  ? AppColors.textDarkPrimary
                                  : AppColors.textLightPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${controller.settingsService.code} (${controller.settingsService.symbol})',
                                style: GoogleFonts.plusJakartaSans(
                                  color: AppColors.primary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: isDark
                                    ? AppColors.textDarkSecondary
                                    : AppColors.textLightSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSectionTitle('PLAN', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      _buildNavigationItem(
                        'Flux Pro',
                        Icons.workspace_premium_outlined,
                        isDark,
                        onTap: () => Get.toNamed(Routes.PRO),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSectionTitle('PRIVACY', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      if (RemoteConfigService.smsDetectionEnabled && controller.smsService != null) ...[
                        Obx(
                          () => _buildToggleTile(
                            title: 'Read bank SMS',
                            subtitle: 'Suggests expenses from bank and UPI messages',
                            icon: Icons.sms_outlined,
                            isDark: isDark,
                            value: controller.smsService!.userEnabled.value,
                            onChanged: controller.setReadBankSms,
                          ),
                        ),
                        _buildDivider(isDark),
                      ],
                      Obx(
                        () => _buildToggleTile(
                          title: 'Crash reports',
                          subtitle: 'Sends details of app crashes so they can be fixed',
                          icon: Icons.bug_report_outlined,
                          isDark: isDark,
                          value: controller.settingsService.crashReports.value,
                          onChanged: controller.settingsService.setCrashReports,
                        ),
                      ),
                      _buildDivider(isDark),
                      Obx(
                        () => _buildToggleTile(
                          title: 'Usage analytics',
                          subtitle: 'Which screens are used, to improve Flux. Never ads.',
                          icon: Icons.insights_outlined,
                          isDark: isDark,
                          value: controller.settingsService.usageAnalytics.value,
                          onChanged: controller.settingsService.setUsageAnalytics,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSectionTitle('NOTIFICATIONS', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      _buildNavigationItem(
                        'Notification Preferences',
                        Icons.notifications_none_rounded,
                        isDark,
                        onTap: () => Get.toNamed(Routes.NOTIFICATION_PREFERENCES),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSectionTitle('APPEARANCE', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      _buildToggleItem(
                        'Dark Mode',
                        Icons.dark_mode_outlined,
                        isDark,
                        controller.isDarkMode,
                        controller.toggleTheme,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSectionTitle('DATA', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      if (RemoteConfigService.statementImportEnabled) ...[
                        _buildNavigationItem(
                          'Import Statement',
                          Icons.upload_file_rounded,
                          isDark,
                          onTap: () => Get.toNamed(Routes.STATEMENT_IMPORT),
                        ),
                        _buildDivider(isDark),
                      ],
                      _buildNavigationItem(
                        'Export Data',
                        Icons.download_rounded,
                        isDark,
                        onTap: () => Get.toNamed(Routes.EXPORT_DATA),
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'Recently Deleted',
                        Icons.restore_from_trash_outlined,
                        isDark,
                        onTap: () => Get.toNamed(Routes.RECENTLY_DELETED),
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'Download All My Data',
                        Icons.cloud_download_outlined,
                        isDark,
                        onTap: controller.exportAllData,
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'Delete Account',
                        Icons.delete_forever_outlined,
                        isDark,
                        onTap: controller.confirmDeleteAccount,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSectionTitle('ABOUT', isDark),
                  _buildCardContainer(
                    isDark,
                    children: [
                      _buildNavigationItem(
                        'Privacy Policy',
                        Icons.privacy_tip_outlined,
                        isDark,
                        onTap: () => controller.openLegal('PRIVACY_POLICY_URL'),
                      ),
                      _buildDivider(isDark),
                      _buildNavigationItem(
                        'Terms of Service',
                        Icons.description_outlined,
                        isDark,
                        onTap: () => controller.openLegal('TERMS_URL'),
                      ),
                      _buildDivider(isDark),
                      Obx(
                        () => _buildInfoItem(
                          'App Version',
                          controller.appVersion.value,
                          Icons.info_outline_rounded,
                          isDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Center(
                    child: SizedBox(
                      width: 180,
                      child: AppDangerButton(
                        label: 'Logout',
                        onPressed: controller.logout,
                      ),
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Security ────────────────────────────────────────────────────────────────

  Widget _buildSecuritySection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('SECURITY', isDark),
        Obx(() {
          final isAppLockOn = controller.isAppLockEnabled.value;
          final biometricAvailable = controller.isBiometricAvailable.value;

          return _buildCardContainer(
            isDark,
            children: [
              _buildToggleTile(
                title: 'App Lock',
                subtitle: isAppLockOn ? null : 'PIN and biometric disabled',
                icon: Icons.lock_outline_rounded,
                isDark: isDark,
                value: controller.isAppLockEnabled.value,
                onChanged: (value) => controller.toggleAppLock(value),
              ),
              _buildDivider(isDark),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: isAppLockOn ? 1 : 0.45,
                child: IgnorePointer(
                  ignoring: !isAppLockOn,
                  child: _buildToggleTile(
                    title: '${controller.securityService.biometricName} Login',
                    subtitle: biometricAvailable
                        ? null
                        : 'No ${controller.securityService.biometricName.toLowerCase()} enrolled on this device',
                    icon: controller.securityService.biometricIcon,
                    isDark: isDark,
                    value: controller.isBiometricEnabled.value,
                    enabled: biometricAvailable,
                    onChanged: (value) => controller.toggleBiometric(value),
                  ),
                ),
              ),
              _buildDivider(isDark),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: isAppLockOn ? 1 : 0.45,
                child: IgnorePointer(
                  ignoring: !isAppLockOn,
                  child: _buildValueItem(
                    'Auto-lock after',
                    '${controller.securityService.autoLockMinutes.value} min',
                    Icons.timer_outlined,
                    isDark,
                    onTap: controller.pickAutoLock,
                  ),
                ),
              ),
              _buildDivider(isDark),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: isAppLockOn ? 1 : 0.45,
                child: IgnorePointer(
                  ignoring: !isAppLockOn,
                  child: _buildNavigationItem(
                    'Change PIN',
                    Icons.pin_outlined,
                    isDark,
                    onTap: controller.openChangePin,
                  ),
                ),
              ),
              if (controller.isEmailAccount) ...[
                _buildDivider(isDark),
                _buildNavigationItem(
                  'Change Password',
                  Icons.password_rounded,
                  isDark,
                  onTap: () => Get.toNamed(Routes.CHANGE_PASSWORD),
                ),
              ],
            ],
          );
        }),
      ],
    );
  }

  // ─── Profile card ─────────────────────────────────────────────────────────

  Widget _buildProfileCard(bool isDark, SettingsController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
        border: isDark
            ? null
            : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const UserAvatar(radius: 30),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(
                  () => Text(
                    controller.authController.userName.value.isNotEmpty
                        ? controller.authController.userName.value
                        : 'Flux User',
                    style: GoogleFonts.manrope(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Obx(
                  () => Text(
                    controller.authController.userEmail.value,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 84,
            child: AppOutlineButton(
              label: 'Profile',
              onPressed: () => Get.toNamed(Routes.PROFILE),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Shared helpers ───────────────────────────────────────────────────────

  Widget _buildSectionTitle(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 8),
      child: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkSecondary
              : AppColors.textLightSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildCardContainer(bool isDark, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: isDark
            ? null
            : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
    );
  }

  Widget _buildNavigationItem(
    String title,
    IconData icon,
    bool isDark, {
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _buildLeadingIcon(icon, isDark),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
      ),
    );
  }

  Widget _buildValueItem(
    String title,
    String value,
    IconData icon,
    bool isDark, {
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _buildLeadingIcon(icon, isDark),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.primary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
          ),
        ],
      ),
    );
  }

  Widget _buildToggleItem(
    String title,
    IconData icon,
    bool isDark,
    RxBool rxValue,
    ValueChanged<bool> onChanged,
  ) {
    return Obx(
      () => _buildToggleTile(
        title: title,
        icon: icon,
        isDark: isDark,
        value: rxValue.value,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildToggleTile({
    required String title,
    String? subtitle,
    required IconData icon,
    required bool isDark,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool enabled = true,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _buildLeadingIcon(icon, isDark),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitle,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 12,
                ),
              ),
            ),
      trailing: Switch(
        value: value,
        onChanged: enabled ? onChanged : null,
        activeThumbColor: AppColors.darkSurface,
        activeTrackColor: AppColors.primary,
        inactiveThumbColor: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
        inactiveTrackColor: isDark
            ? AppColors.darkSurface
            : AppColors.lightBackground,
      ),
    );
  }

  Widget _buildLeadingIcon(IconData icon, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 20,
        color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
      ),
    );
  }

  Widget _buildInfoItem(
    String title,
    String value,
    IconData icon,
    bool isDark,
  ) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _buildLeadingIcon(icon, isDark),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Text(
        value,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkSecondary
              : AppColors.textLightSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ─── Currency picker ──────────────────────────────────────────────────────

  void _showCurrencyPicker(BuildContext context, bool isDark) {
    Get.bottomSheet(
      Container(
        height: Get.height * 0.7,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Select Currency',
              style: GoogleFonts.manrope(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.separated(
                itemCount: CurrencyData.currencies.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  thickness: 1,
                  indent: 20,
                  endIndent: 20,
                  color: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurface,
                ),
                itemBuilder: (context, index) {
                  final currency = CurrencyData.currencies[index];
                  final isSelected =
                      controller.settingsService.code == currency['code'];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.2)
                            : (isDark
                                  ? AppColors.darkSurface
                                  : AppColors.lightSurface),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          currency['symbol']!,
                          style: GoogleFonts.manrope(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? AppColors.primary
                                : (isDark
                                      ? AppColors.textDarkPrimary
                                      : AppColors.textLightPrimary),
                          ),
                        ),
                      ),
                    ),
                    title: Text(
                      currency['country']!,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary,
                      ),
                    ),
                    subtitle: Text(
                      currency['code']!,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.textDarkSecondary
                            : AppColors.textLightSecondary,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                          )
                        : null,
                    onTap: () {
                      controller.updateCurrency(
                        currency['symbol']!,
                        currency['code']!,
                      );
                      Get.back();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }
} // ← end of SettingsScreen
