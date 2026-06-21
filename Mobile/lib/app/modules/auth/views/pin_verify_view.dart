import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/pin_verify_controller.dart';

class PinVerifyScreen extends GetView<PinVerifyController> {
  const PinVerifyScreen({super.key});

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

  Widget _buildPinIndicator() {
    return Obx(
      () => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(controller.pinLength.value, (index) {
          bool isFilled = index < controller.pin.value.length;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: isFilled
                  ? const Color(0xFFC6F135)
                  : const Color(0xFF2A2A2A),
              border: isFilled
                  ? null
                  : Border.all(color: const Color(0xFF353534), width: 2),
              shape: BoxShape.circle,
              boxShadow: isFilled
                  ? [
                      BoxShadow(
                        color: const Color(0xFFC6F135).withValues(alpha: 0.4),
                        blurRadius: 15,
                        spreadRadius: 0,
                      ),
                    ]
                  : [],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildKeypadButton(String digit) {
    return Container(
      width: 80,
      height: 80,
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        shape: BoxShape.circle,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => controller.onKeyPress(digit),
          borderRadius: BorderRadius.circular(40),
          highlightColor: const Color(0xFFC6F135).withValues(alpha: 0.1),
          splashColor: const Color(0xFFC6F135).withValues(alpha: 0.1),
          child: Center(
            child: Text(
              digit,
              style: GoogleFonts.dmMono(
                fontSize: 24,
                fontWeight: FontWeight.w500,
                color: const Color(0xFFFEFFEC),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadIcon(
    IconData icon,
    VoidCallback onTap, {
    double opacity = 1.0,
    Color color = const Color(0xFFFEFFEC),
  }) {
    return SizedBox(
      width: 80,
      height: 80,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(40),
          child: Center(
            child: Icon(icon, color: color.withValues(alpha: opacity), size: 24),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      body: Stack(
        children: [
          // Background Decor
          Positioned(
            top: -50,
            right: -50,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFC6F135).withValues(alpha: 0.15),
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
                      padding: const EdgeInsets.symmetric(horizontal: 32.0),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const SizedBox(height: 48),
                            Text(
                              "Welcome Back",
                              style: GoogleFonts.manrope(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFFEFFEC),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              "Enter your PIN to unlock Flux",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                color: const Color(0xFFC5C9AE).withValues(alpha: 0.8),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Obx(
                              () => AnimatedOpacity(
                                opacity:
                                    controller.authController.isLoading.value
                                    ? 1
                                    : 0,
                                duration: const Duration(milliseconds: 150),
                                child: const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFFC6F135),
                                  ),
                                ),
                              ),
                            ),
                            const Spacer(flex: 3),
                            _buildLengthToggle(),
                            const SizedBox(height: 16),
                            _buildPinIndicator(),
                            const Spacer(flex: 2),

                            // Numeric Numpad
                            SizedBox(
                              width: 320,
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildKeypadButton("1"),
                                      _buildKeypadButton("2"),
                                      _buildKeypadButton("3"),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildKeypadButton("4"),
                                      _buildKeypadButton("5"),
                                      _buildKeypadButton("6"),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildKeypadButton("7"),
                                      _buildKeypadButton("8"),
                                      _buildKeypadButton("9"),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Obx(() {
                                        if (!controller.securityService.isBiometricEnabled.value ||
                                            !controller.securityService.isBiometricAvailable.value) {
                                          return const SizedBox(width: 80, height: 80);
                                        }
                                        return _buildKeypadIcon(
                                          controller.securityService.biometricIcon,
                                          controller.onBiometricTap,
                                          color: const Color(0xFFC6F135),
                                        );
                                      }),
                                      _buildKeypadButton("0"),
_buildKeypadIcon(
                                         Icons.backspace_outlined,
                                         controller.handleDelete,
                                       ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(flex: 2),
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
}
