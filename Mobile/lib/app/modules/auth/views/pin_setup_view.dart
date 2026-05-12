import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/pin_setup_controller.dart';

class PinSetupScreen extends GetView<PinSetupController> {
  const PinSetupScreen({Key? key}) : super(key: key);

  Widget _buildPinIndicator() {
    return Obx(() {
      final currentPin = controller.isConfirming.value ? controller.confirmPin.value : controller.pin.value;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(controller.pinLength.value, (index) {
          bool isFilled = index < currentPin.length;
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
                  : Border.all(
                      color: const Color(0xFF353534),
                      width: 2,
                    ),
              shape: BoxShape.circle,
              boxShadow: isFilled
                  ? [
                      BoxShadow(
                        color: const Color(0xFFC6F135).withOpacity(0.4),
                        blurRadius: 15,
                        spreadRadius: 0,
                      ),
                    ]
                  : [],
            ),
          );
        }),
      );
    });
  }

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
            color: isSelected
                ? const Color(0xFFC6F135)
                : Colors.transparent,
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
          highlightColor: const Color(0xFFC6F135).withOpacity(0.1),
          splashColor: const Color(0xFFC6F135).withOpacity(0.1),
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
            child: Icon(
              icon,
              color: color.withOpacity(opacity),
              size: 24,
            ),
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
                  color: const Color(0xFFC6F135).withOpacity(0.15),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 120, sigmaY: 120),
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2B7A01).withOpacity(0.10),
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 26),

                          Obx(() => Text(
                            controller.isConfirming.value ? "Confirm your PIN" : "Create your PIN",
                            style: GoogleFonts.manrope(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: const Color(0xFFFEFFEC),
                            ),
                          )),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 280,
                            child: Obx(() => Text(
                              controller.isConfirming.value 
                                ? "Re-enter your code to confirm it's correct."
                                : "Set a secure ${controller.pinLength.value}-digit code to protect your ledger and transactions.",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                color: const Color(0xFFC5C9AE).withOpacity(0.8),
                              ),
                            )),
                          ),
                          const Spacer(flex: 2),

                          _buildPinIndicator(),
                          const Spacer(flex: 2),

                          _buildLengthToggle(),
                          const Spacer(flex: 3),

                          SizedBox(
                            width: 320,
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildKeypadButton("1"),
                                    _buildKeypadButton("2"),
                                    _buildKeypadButton("3"),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildKeypadButton("4"),
                                    _buildKeypadButton("5"),
                                    _buildKeypadButton("6"),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildKeypadButton("7"),
                                    _buildKeypadButton("8"),
                                    _buildKeypadButton("9"),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildKeypadIcon(
                                      Icons.fingerprint,
                                      () {},
                                      color: const Color(0xFFC5C9AE),
                                      opacity: 0.4,
                                    ),
                                    _buildKeypadButton("0"),
                                    _buildKeypadIcon(
                                      Icons.backspace_outlined,
                                      controller.onDelete,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Spacer(flex: 4),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
