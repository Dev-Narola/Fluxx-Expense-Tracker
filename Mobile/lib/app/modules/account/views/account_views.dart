import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/widgets/inputs/app_text_field.dart';
import '../controllers/account_controller.dart';

class _FormScaffold extends StatelessWidget {
  const _FormScaffold({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: FullScreenAppBar(title: title),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }
}

class ForgotPasswordView extends GetView<AccountController> {
  const ForgotPasswordView({super.key});

  @override
  Widget build(BuildContext context) {
    return _FormScaffold(
      title: 'Reset Password',
      children: [
        AppTextField(
          label: 'Email',
          hintText: 'you@example.com',
          controller: controller.emailController,
          prefixIcon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 24),
        Obx(() {
          if (!controller.otpSent.value) {
            return AppButton(
              label: 'Send Reset Code',
              onPressed: controller.sendResetOtp,
              isLoading: controller.isLoading.value,
            );
          }
          return Column(
            children: [
              AppTextField(
                label: 'Code',
                hintText: '6-digit code',
                controller: controller.otpController,
                prefixIcon: Icons.pin_outlined,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 20),
              AppTextField(
                label: 'New Password',
                hintText: '8+ chars, a number and a symbol',
                controller: controller.newPasswordController,
                prefixIcon: Icons.lock_outline_rounded,
                obscureText: true,
              ),
              const SizedBox(height: 24),
              AppButton(
                label: 'Reset Password',
                onPressed: controller.resetPassword,
                isLoading: controller.isLoading.value,
              ),
              TextButton(
                onPressed: controller.isLoading.value ? null : controller.sendResetOtp,
                child: const Text('Resend code'),
              ),
            ],
          );
        }),
      ],
    );
  }
}

class ChangePasswordView extends GetView<AccountController> {
  const ChangePasswordView({super.key});

  @override
  Widget build(BuildContext context) {
    return _FormScaffold(
      title: 'Change Password',
      children: [
        AppTextField(
          label: 'Current Password',
          hintText: 'Current password',
          controller: controller.currentPasswordController,
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: true,
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'New Password',
          hintText: '8+ chars, a number and a symbol',
          controller: controller.newPasswordController,
          prefixIcon: Icons.lock_reset_rounded,
          obscureText: true,
        ),
        const SizedBox(height: 32),
        Obx(() => AppButton(
              label: 'Update Password',
              onPressed: controller.changePassword,
              isLoading: controller.isLoading.value,
            )),
      ],
    );
  }
}

class NotificationPreferencesView extends GetView<AccountController> {
  const NotificationPreferencesView({super.key});

  static const _sections = <String, Map<String, String>>{
    'Wallet': {'low_balance': 'Low balance alert', 'income_added': 'Income added'},
    'Expenses': {
      'expense_saved': 'Expense saved',
      'recurring_expense_reminders': 'Recurring expense reminders',
      'budget_warnings': 'Budget 80% / 100% warnings',
    },
    'Subscriptions': {
      'sub_7_days': '7 days before billing',
      'sub_3_days': '3 days before billing',
      'sub_1_day': '1 day before billing',
      'sub_renewed': 'Renewed / billed',
      'sub_trial_ending': 'Trial ending',
    },
    'Borrow & Lend': {
      'sms_delivery': 'Auto-send SMS to contacts',
      'loan_due': 'Loan due reminders',
      'settlement': 'Settlement recorded',
    },
    'Summaries': {'daily_summary': 'Daily summary', 'weekly_summary': 'Weekly summary'},
  };

  @override
  Widget build(BuildContext context) {
    // Deferred: updating observables during build throws in GetX.
    if (controller.prefs.isEmpty) Future.microtask(controller.loadPreferences);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelStyle = GoogleFonts.dmMono(
      fontSize: 12,
      letterSpacing: 2.0,
      color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
    );

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Notifications'),
      body: Obx(() {
        final prefs = controller.prefs;
        if (prefs.isEmpty) {
          return Center(
            child: controller.isLoading.value
                ? const CircularProgressIndicator()
                : TextButton(onPressed: controller.loadPreferences, child: const Text('Retry')),
          );
        }
        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            for (final section in _sections.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 8, 4),
                child: Text(section.key.toUpperCase(), style: labelStyle),
              ),
              for (final item in section.value.entries)
                SwitchListTile(
                  title: Text(item.value),
                  value: prefs[item.key] == true,
                  onChanged: (v) => controller.setPreference(item.key, v),
                ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 8, 4),
              child: Text('QUIET HOURS', style: labelStyle),
            ),
            SwitchListTile(
              title: const Text('Mute non-critical alerts'),
              subtitle: Text('${prefs['quiet_hours_start']} – ${prefs['quiet_hours_end']}'),
              value: prefs['quiet_hours_enabled'] == true,
              onChanged: (v) => controller.setPreference('quiet_hours_enabled', v),
            ),
            ListTile(
              title: const Text('Start'),
              trailing: Text('${prefs['quiet_hours_start']}'),
              onTap: () => _pickTime(context, 'quiet_hours_start'),
            ),
            ListTile(
              title: const Text('End'),
              trailing: Text('${prefs['quiet_hours_end']}'),
              onTap: () => _pickTime(context, 'quiet_hours_end'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _pickTime(BuildContext context, String key) async {
    final parts = '${controller.prefs[key] ?? '22:00'}'.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 22,
        minute: int.tryParse(parts.last) ?? 0,
      ),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await controller.setPreference(key, value);
  }
}
