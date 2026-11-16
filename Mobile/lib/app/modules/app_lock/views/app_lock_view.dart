import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/colors.dart';
import '../../../core/values/app_strings.dart';
import '../controllers/app_lock_controller.dart';

class AppLockView extends GetView<AppLockController> {
  const AppLockView({super.key});

  @override
  Widget build(BuildContext context) {
    // On resume the lock is pushed over the screen the user was on;
    // Back must not pop it and reveal that screen.
    return PopScope(
      canPop: !controller.isResumeLock,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Stack(
        children: [
          Positioned(
            top: -50,
            right: -40,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 110, sigmaY: 110),
              child: Container(
                width: 260,
                height: 260,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x33C6F135),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 20,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          children: [
                            const SizedBox(height: 24),
                            _buildBranding(),
                            const Spacer(),
                            const SizedBox(height: 32),
                            _buildPinSection(),
                            const SizedBox(height: 28),
                            Obx(
                              () => AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: controller.errorMessage.value.isEmpty
                                    ? const SizedBox(height: 22)
                                    : Text(
                                        controller.isLockedOut.value
                                            ? 'Too many attempts. Try again in ${controller.lockoutSeconds.value}s'
                                            : controller.errorMessage.value,
                                        textAlign: TextAlign.center,
                                        key: ValueKey(
                                          '${controller.errorMessage.value}-${controller.lockoutSeconds.value}',
                                        ),
                                        style: GoogleFonts.plusJakartaSans(
                                          color: AppColors.error,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            _buildKeypad(),
                            const Spacer(),
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: () {
                                controller.forgotPin();
                              },
                              child: Text(
                                'Forgot PIN',
                                style: GoogleFonts.plusJakartaSans(
                                  color: AppColors.textDarkSecondary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBranding() {
    return Column(
      children: [
        Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.28),
                blurRadius: 36,
                spreadRadius: -6,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset('assets/images/flux_logo.png', fit: BoxFit.cover),
        ),
        const SizedBox(height: 24),
        Text(
          AppStrings.appName,
          style: GoogleFonts.manrope(
            color: AppColors.textDarkPrimary,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Enter your PIN to continue',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.textDarkSecondary,
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  Widget _buildPinSection() {
    return Obx(() {
      final trigger = controller.shakeTrigger.value;

      return TweenAnimationBuilder<double>(
        key: ValueKey(trigger),
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        builder: (context, value, child) {
          final damping = 1 - value.clamp(0, 1).toDouble();
          final offset = math.sin(value * math.pi * 8) * 14 * damping;
          return Transform.translate(offset: Offset(offset, 0), child: child);
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            controller.pinLength,
            (index) => Obx(
              () => AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index < controller.input.value.length
                      ? AppColors.primary
                      : AppColors.darkSurfaceContainerHigh,
                  border: index < controller.input.value.length
                      ? null
                      : Border.all(color: AppColors.darkOutline, width: 1.6),
                  boxShadow: index < controller.input.value.length
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 14,
                          ),
                        ]
                      : const [],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildKeypad() {
    return Obx(() {
      if (controller.isLoading.value) {
        return SizedBox(
          width: 320,
          height: 390, // Match keypad approximate height
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: AppColors.primary),
                const SizedBox(height: 24),
                Text(
                  'Unlocking...',
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.textDarkPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return SizedBox(
        width: 320,
        child: Column(
          children: [
            _buildKeypadRow(const ['1', '2', '3']),
            const SizedBox(height: 18),
            _buildKeypadRow(const ['4', '5', '6']),
            const SizedBox(height: 18),
            _buildKeypadRow(const ['7', '8', '9']),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (!controller.securityService.isBiometricEnabled.value ||
                    !controller.securityService.isBiometricAvailable.value ||
                    controller.isPinLocked)
                  const SizedBox(width: 84, height: 84)
                else
                  _buildActionButton(
                    icon: controller.securityService.biometricIcon,
                    onTap: () {
                      controller.authenticateWithBiometric();
                    },
                    color: AppColors.primary,
                  ),
                _buildDigitButton('0'),
                _buildActionButton(
                  icon: Icons.backspace_outlined,
                  onTap: controller.onBackspace,
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: digits.map(_buildDigitButton).toList(),
    );
  }

  Widget _buildDigitButton(String digit) {
    return Obx(
      () => Opacity(
        opacity: controller.isLockedOut.value || controller.isPinLocked ? 0.45 : 1,
        child: SizedBox(
          width: 84,
          height: 84,
          child: Material(
            color: AppColors.darkSurface,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: controller.isLockedOut.value || controller.isPinLocked
                  ? null
                  : () => controller.onKeyPress(digit),
              child: Center(
                child: Text(
                  digit,
                  style: GoogleFonts.dmMono(
                    color: AppColors.textDarkPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onTap,
    Color color = AppColors.textDarkPrimary,
  }) {
    return SizedBox(
      width: 84,
      height: 84,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(child: Icon(icon, color: color, size: 28)),
        ),
      ),
    );
  }
}
