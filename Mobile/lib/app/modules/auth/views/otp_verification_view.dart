import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/buttons/app_button.dart';
import '../controllers/otp_verification_controller.dart';

class OtpVerificationScreen extends GetView<OtpVerificationController> {
  const OtpVerificationScreen({super.key});

  // Design system colors
  static const _surface = Color(0xFF131313);
  static const _surfaceContainerLow = Color(0xFF1C1B1B);
  static const _surfaceContainerHigh = Color(0xFF2A2A2A);
  static const _primary = Color(0xFFC6F135);
  static const _onSurface = Color(0xFFE5E2E1);
  static const _onSurfaceVariant = Color(0xFFC5C9AE);
  static const _outline = Color(0xFF8E937B);
  static const _outlineVariant = Color(0xFF444934);

  void _onKeyEvent(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        controller.controllers[index].text.isEmpty &&
        index > 0) {
      controller.focusNodes[index - 1].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                _buildBackButton(),
                const SizedBox(height: 40),
                _buildHeader(),
                const SizedBox(height: 48),
                _buildOtpFields(),
                const SizedBox(height: 32),
                _buildTimerSection(),
                const SizedBox(height: 100),
                _buildVerifyButton(),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return GestureDetector(
      onTap: () => Get.back(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: _surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(
          Icons.arrow_back_ios_new_rounded,
          color: _onSurface,
          size: 18,
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: _primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.mark_email_read_rounded, color: _primary, size: 28),
        ),
        const SizedBox(height: 24),
        Text(
          'Check your email',
          style: GoogleFonts.manrope(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: _onSurface,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        RichText(
          text: TextSpan(
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              color: _outline,
              height: 1.5,
            ),
            children: [
              const TextSpan(
                text: "We've sent a 6-digit verification code to ",
              ),
              TextSpan(
                text: controller.email,
                style: const TextStyle(
                  color: _onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOtpFields() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(6, (index) {
        return _buildOtpBox(index);
      }),
    );
  }

  Widget _buildOtpBox(int index) {
    return GetBuilder<OtpVerificationController>(
      builder: (_) {
        final hasValue = controller.controllers[index].text.isNotEmpty;
        return SizedBox(
          width: 50,
          height: 58,
          child: Focus(
            onKeyEvent: (node, event) {
              _onKeyEvent(index, event);
              return KeyEventResult.ignored;
            },
            child: TextField(
              controller: controller.controllers[index],
              focusNode: controller.focusNodes[index],
              enableInteractiveSelection: false, // S2: no copy/paste of amounts
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 1,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.spaceGrotesk(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: _onSurface,
              ),
              cursorColor: _primary,
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: hasValue
                    ? _surfaceContainerHigh
                    : _surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _primary.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: hasValue
                      ? BorderSide(
                          color: _outlineVariant.withValues(alpha: 0.4),
                          width: 1,
                        )
                      : BorderSide.none,
                ),
              ),
              onChanged: (value) => controller.onChanged(value, index),
            ),
          ),
        );
      }
    );
  }

  Widget _buildTimerSection() {
    return Center(
      child: Obx(() => Column(
        children: [
          if (controller.secondsRemaining.value > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: _surfaceContainerLow,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timer_outlined, color: _outline, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'Resend code in ${controller.formattedTime}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: _outline,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Text(
              "Didn't receive the code?",
              style: GoogleFonts.plusJakartaSans(fontSize: 14, color: _outline),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 150,
              child: AppOutlineButton(
                label: 'Resend Code',
                onPressed: controller.resendCode,
              ),
            ),
          ],
        ],
      )),
    );
  }

  Widget _buildVerifyButton() {
    return Obx(() {
      return SizedBox(
        width: double.infinity,
        child: AppButton(
          label: 'Verify',
          onPressed: controller.isComplete && !controller.isVerifying.value ? controller.verifyOtp : null,
          isLoading: controller.isVerifying.value,
        ),
      );
    });
  }
}
