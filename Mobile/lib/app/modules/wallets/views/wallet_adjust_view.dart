import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import '../controllers/wallet_adjust_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class WalletAdjustScreen extends GetView<WalletAdjustController> {
  const WalletAdjustScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: const FullScreenAppBar(title: 'Adjust Balance'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Color(0xFF3B82F6)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          "Manual adjustments bypass standard logging. Please provide your PIN for security verification.",
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                Text(
                  "New Exact Balance",
                  style: GoogleFonts.inter(color: const Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller.amountController,
                  enableInteractiveSelection: false, // S2: no copy/paste of amounts
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    prefixText: "${Get.find<SettingsService>().symbol} ",
                    prefixStyle: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  "Reason",
                  style: GoogleFonts.inter(color: const Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller.reasonController,
                  style: GoogleFonts.inter(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: "E.g., Re-syncing with bank account",
                    hintStyle: GoogleFonts.inter(
                      color: const Color(0xFF475569),
                    ),
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  "Enter PIN",
                  style: GoogleFonts.inter(color: const Color(0xFFEF4444)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller.pinController,
                  obscureText: true,
                  enableInteractiveSelection: false, // S2: no copy/paste of amounts
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 24,
                    letterSpacing: 8,
                  ),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    counterText: "",
                  ),
                ),
                const SizedBox(height: 48),

                Obx(
                  () => SizedBox(
                    width: double.infinity,
                    child: AppDangerButton(
                      label: 'Confirm Adjust',
                      onPressed: controller.walletController.isLoading.value
                          ? null
                          : controller.adjustBalance,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
