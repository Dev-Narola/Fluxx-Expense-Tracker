import 'package:flutter/material.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/constants/colors.dart';
import '../../auth/controllers/auth_controller.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'User Profile'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            _buildProfileHeader(isDark, authController),
            const SizedBox(height: 48),
            _buildInfoSection(isDark, authController),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(bool isDark, AuthController auth) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  width: 4,
                ),
              ),
              child: Obx(() {
                final avatarUrl = auth.userAvatar.value;
                return CircleAvatar(
                  radius: 60,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  backgroundImage: avatarUrl.isNotEmpty
                      ? NetworkImage(avatarUrl)
                      : null,
                  child: avatarUrl.isEmpty
                      ? Text(
                          auth.userName.value.isNotEmpty
                              ? auth.userName.value[0].toUpperCase()
                              : 'F',
                          style: GoogleFonts.manrope(
                            color: AppColors.primary,
                            fontSize: 48,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : null,
                );
              }),
            ),
            GestureDetector(
              onTap: () => Get.toNamed(Routes.EDIT_PROFILE),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.darkBackground : Colors.white,
                    width: 3,
                  ),
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Obx(
          () => Text(
            auth.userName.value.isNotEmpty ? auth.userName.value : 'Flux User',
            style: GoogleFonts.manrope(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Obx(
          () => Text(
            auth.userEmail.value,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: 120,
          child: AppOutlineButton(
            label: 'Edit Profile',
            onPressed: () => Get.toNamed(Routes.EDIT_PROFILE),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection(bool isDark, AuthController auth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ACCOUNT DETAILS',
          style: GoogleFonts.spaceGrotesk(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.0,
          ),
        ),
        const SizedBox(height: 16),
        _buildInfoCard(isDark, [
          _buildInfoTile(
            'Display Name',
            auth.userName.value,
            Icons.person_outline_rounded,
            isDark,
          ),
          _buildDivider(isDark),
          Obx(
            () => _buildInfoTile(
              'Email Address',
              auth.userEmail.value,
              Icons.email_outlined,
              isDark,
            ),
          ),
          _buildDivider(isDark),
          Obx(
            () => _buildInfoTile(
              'Phone Number',
              auth.userPhone.value,
              Icons.phone_outlined,
              isDark,
            ),
          ),
          _buildDivider(isDark),
          _buildInfoTile(
            'Account Status',
            'Verified',
            Icons.verified_user_outlined,
            isDark,
            valueColor: AppColors.success,
          ),
          _buildDivider(isDark),
          Obx(() {
            final since = auth.memberSince.value;
            return _buildInfoTile(
              'Member Since',
              since == null ? '—' : DateFormat('MMMM yyyy').format(since.toLocal()),
              Icons.calendar_today_outlined,
              isDark,
            );
          }),
        ]),
      ],
    );
  }

  Widget _buildInfoCard(bool isDark, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
        border: isDark
            ? null
            : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildInfoTile(
    String label,
    String value,
    IconData icon,
    bool isDark, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isNotEmpty ? value : 'Not set',
                  style: GoogleFonts.plusJakartaSans(
                    color:
                        valueColor ??
                        (isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 72,
      color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
    );
  }
}
