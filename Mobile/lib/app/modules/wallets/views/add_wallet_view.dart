import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flux/app/core/constants/colors.dart';
import '../controllers/add_wallet_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class AddWalletView extends GetView<AddWalletController> {
  const AddWalletView({super.key});

  final List<Map<String, dynamic>> walletTypes = const [
    {'name': 'Bank', 'icon': Icons.account_balance_rounded},
    {'name': 'Cash', 'icon': Icons.payments_rounded},
    {'name': 'Digital', 'icon': Icons.account_balance_wallet_rounded},
    {'name': 'Card', 'icon': Icons.credit_card_rounded},
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkSurface
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: isDark ? Colors.white : Colors.black,
          ),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Add Wallet',
          style: GoogleFonts.manrope(
            color: isDark ? Colors.white : Colors.black,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card (3D Config style)
              _buildHeaderCard(isDark),
              const SizedBox(height: 32),

              // Initial Balance Section
              _buildSectionTitle('INITIAL BALANCE', isDark),
              const SizedBox(height: 12),
              _buildBalanceInput(isDark),
              const SizedBox(height: 32),

              // Wallet Name
              _buildSectionTitle('WALLET NAME', isDark),
              const SizedBox(height: 12),
              _buildNameInput(isDark),
              const SizedBox(height: 32),

              // Wallet Type
              _buildSectionTitle('WALLET TYPE', isDark),
              const SizedBox(height: 16),
              _buildTypeSelector(isDark),
              const SizedBox(height: 32),

              // Settings/Toggles
              _buildSectionTitle('SETTINGS', isDark),
              const SizedBox(height: 16),
              Obx(() => Column(
                children: [
                  _buildToggleItem(
                    title: 'Include in Net Worth',
                    value: controller.includeInNetWorth.value,
                    onChanged: controller.setIncludeInNetWorth,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 12),
                  _buildToggleItem(
                    title: 'Direct Sync',
                    value: controller.isDirectSync.value,
                    onChanged: controller.setIsDirectSync,
                    isDark: isDark,
                  ),
                ],
              )),
              const SizedBox(height: 48),

              // Action Button
              _buildSaveButton(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard(bool isDark) {
    return Container(
      width: double.infinity,
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF2C2C2C), const Color(0xFF1A1A1A)]
              : [const Color(0xFFF5F5F5), const Color(0xFFE0E0E0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.4),
                    AppColors.primary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'CONFIGURATION',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Set up your wallet\nparameters',
                  style: GoogleFonts.manrope(
                    color: isDark ? Colors.white : Colors.black,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        color: isDark ? Colors.white54 : Colors.black54,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildBalanceInput(bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          Get.find<SettingsService>().symbol,
          style: GoogleFonts.manrope(
            color: isDark ? Colors.white : Colors.black,
            fontSize: 32,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller.balanceController,
            enableInteractiveSelection: false, // S2: no copy/paste of amounts
            keyboardType: TextInputType.number,
            style: GoogleFonts.dmMono(
              color: isDark ? Colors.white : Colors.black,
              fontSize: 40,
              fontWeight: FontWeight.w500,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: '0.00',
              hintStyle: TextStyle(color: Colors.white24),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNameInput(bool isDark) {
    return TextField(
      controller: controller.nameController,
      style: GoogleFonts.manrope(
        color: isDark ? Colors.white : Colors.black,
        fontSize: 16,
      ),
      decoration: InputDecoration(
        hintText: 'e.g. HDFC Bank',
        hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.black26),
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),
    );
  }

  Widget _buildTypeSelector(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: walletTypes.map((type) {
        return Obx(() {
          final isSelected = controller.selectedType.value == type['name'];
          return GestureDetector(
            onTap: () => controller.setType(type['name']),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.05)),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    type['icon'],
                    color: isSelected
                        ? Colors.black
                        : (isDark ? Colors.white54 : Colors.black54),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  type['name'],
                  style: GoogleFonts.plusJakartaSans(
                    color: isSelected
                        ? AppColors.primary
                        : (isDark ? Colors.white38 : Colors.black38),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        });
      }).toList(),
    );
  }

  Widget _buildToggleItem({
    required String title,
    required bool value,
    required Function(bool) onChanged,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.manrope(
              color: isDark ? Colors.white70 : Colors.black87,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: controller.saveWallet,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
        child: Text(
          'Save and Finish',
          style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
