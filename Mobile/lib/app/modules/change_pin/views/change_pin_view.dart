import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/colors.dart';
import '../controllers/change_pin_controller.dart';

class ChangePinView extends GetView<ChangePinController> {
  const ChangePinView({super.key});

  Widget _buildLengthToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0E0E),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleButton("4-DIGIT", 4),
          const SizedBox(width: 4),
          _buildToggleButton("6-DIGIT", 6),
        ],
      ),
    );
  }

  Widget _buildToggleButton(String label, int length) {
    return Obx(() {
      bool isSelected = controller.pinLength.value == length;
      return GestureDetector(
        onTap: () => controller.setPinLength(length),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFC6F135) : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected
                  ? const Color(0xFF556B00)
                  : const Color(0xFFC5C9AE),
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Stack(
        children: [
          Positioned(
            bottom: -60,
            left: -40,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 110, sigmaY: 110),
              child: Container(
                width: 280,
                height: 280,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x222B7A01),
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
                        horizontal: 24,
                        vertical: 20,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IconButton(
                              onPressed: controller.cancelFlow,
                              icon: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: AppColors.textDarkPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Obx(
                              () => Text(
                                controller.progressLabel,
                                style: GoogleFonts.spaceGrotesk(
                                  color: AppColors.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Obx(
                              () => Text(
                                controller.title,
                                style: GoogleFonts.manrope(
                                  color: AppColors.textDarkPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Obx(
                              () => Text(
                                'Use a ${controller.pinLength.value}-digit PIN that you can remember easily.',
                                style: GoogleFonts.plusJakartaSans(
                                  color: AppColors.textDarkSecondary,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const Spacer(),
                            const SizedBox(height: 32),
                            Center(child: _buildLengthToggle()),
                            const SizedBox(height: 16),
                            _buildPinIndicator(),
                            const SizedBox(height: 24),
                            Obx(
                              () => AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: controller.errorMessage.value.isEmpty
                                    ? const SizedBox(height: 22)
                                    : Text(
                                        controller.errorMessage.value,
                                        key: ValueKey(
                                          controller.errorMessage.value,
                                        ),
                                        style: GoogleFonts.plusJakartaSans(
                                          color: AppColors.error,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Center(child: _buildKeypad()),
                            const Spacer(),
                            const SizedBox(height: 24),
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

  Widget _buildPinIndicator() {
    return Obx(
      () => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          controller.pinLength.value,
          (index) => AnimatedContainer(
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
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad() {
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
              const SizedBox(width: 84, height: 84),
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
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: digits.map(_buildDigitButton).toList(),
    );
  }

  Widget _buildDigitButton(String digit) {
    return SizedBox(
      width: 84,
      height: 84,
      child: Material(
        color: AppColors.darkSurface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => controller.onKeyPress(digit),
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
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 84,
      height: 84,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(icon, color: AppColors.textDarkPrimary, size: 28),
          ),
        ),
      ),
    );
  }
}
