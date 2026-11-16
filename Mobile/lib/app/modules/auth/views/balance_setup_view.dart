import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/balance_setup_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class BalanceSetupScreen extends GetView<BalanceSetupController> {
  const BalanceSetupScreen({super.key});

  Widget _buildTopAppBar() {
    return Padding(
      padding: const EdgeInsets.only(top: 16.0, bottom: 32.0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: Color(0xFF1C1B1B),
            shape: BoxShape.circle,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => Get.back(),
              child: const Center(
                child: Icon(
                  Icons.arrow_back,
                  color: Color(0xFFFEFFEC),
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      body: Stack(
        children: [
          Positioned(
            top: -screenHeight * 0.1,
            right: -screenWidth * 0.1,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
              child: Container(
                width: screenWidth * 0.5,
                height: screenHeight * 0.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFC6F135).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -screenHeight * 0.1,
            left: -screenWidth * 0.1,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 120, sigmaY: 120),
              child: Container(
                width: screenWidth * 0.4,
                height: screenHeight * 0.4,
                decoration: BoxDecoration(
                  color: const Color(0xFF2B7A01).withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildTopAppBar(),

                          Text(
                            "What's your current balance?",
                            textAlign: TextAlign.center,
                            style: GoogleFonts.manrope(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: const Color(0xFFFEFFEC),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Enter the total amount currently in your bank accounts and wallet.",
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              color: const Color(0xFFC5C9AE).withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 48),
                          
                          GestureDetector(
                            onTap: () => controller.focusNode.requestFocus(),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.only(bottom: 40.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        Get.find<SettingsService>().symbol,
                                        style: GoogleFonts.dmMono(
                                          fontSize: 24,
                                          color: const Color(0xFF86DB60),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Obx(() => Text(
                                            controller.formattedAmount,
                                            style: GoogleFonts.dmMono(
                                              fontSize: 44,
                                              fontWeight: FontWeight.w500,
                                              letterSpacing: -1.5,
                                              color: Colors.white,
                                            ),
                                          )),
                                          const SizedBox(width: 4),
                                          FadeTransition(
                                            opacity: controller.blinkController,
                                            child: Container(
                                              height: 44,
                                              width: 2,
                                              color: const Color(0xFFC6F135),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Container(
                                    height: 2,
                                    width: 192,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          const Color(0xFFC6F135).withValues(alpha: 0.5),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),

                                  SizedBox(
                                    width: 1,
                                    height: 1,
                                    child: Opacity(
                                      opacity: 0.0,
                                      child: TextField(
                                        focusNode: controller.focusNode,
                                        controller: controller.textController,
                                        enableInteractiveSelection: false, // S2: no copy/paste of amounts
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                                        ],
                                        autofocus: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            margin: const EdgeInsets.only(bottom: 48),
                            decoration: BoxDecoration(
                              color: const Color(0xFFC6F135).withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFC6F135).withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFC6F135).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.info_outline,
                                    color: Color(0xFFC6F135),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    "This will be used as your opening balance for the current month's ledger tracking. You can adjust individual account balances later in settings.",
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 0.5,
                                      height: 1.6,
                                      color: const Color(0xFFC6F135),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 48),
                        ],
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                  child: SizedBox(
                    width: double.infinity,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFC6F135).withValues(alpha: 0.15),
                            offset: const Offset(0, 12),
                            blurRadius: 32,
                          ),
                        ],
                      ),
                      child: Obx(() => AppButton(
                        label: 'Confirm Balance',
                        onPressed: controller.amount.value.isEmpty || controller.isLoading.value
                            ? null
                            : controller.confirmBalance,
                        isLoading: controller.isLoading.value,
                      )),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
