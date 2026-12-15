import 'package:flutter/material.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:get/get.dart';
import 'package:flux/app/core/services/settings_service.dart';

String formatInr(num value) {
  final settings = Get.find<SettingsService>();
  final formatter = NumberFormat.currency(
    locale: settings.code == 'INR' ? 'en_IN' : 'en_US',
    symbol: settings.symbol,
    decimalDigits: value % 1 == 0 ? 0 : 2,
  );
  return formatter.format(value);
}

Color ledgerAmountColor(num value) {
  if (value > 0) return AppColors.primary;
  if (value < 0) return AppColors.error;
  return AppColors.textDarkSecondary;
}

class BorrowLendAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;
  final VoidCallback? onTap;

  const BorrowLendAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 52,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.substring(0, 1).toUpperCase())
        .join();

    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF313B08), Color(0xFF1C1B1B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      clipBehavior: Clip.antiAlias,
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? Image.network(
              photoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _Initials(initials: initials),
            )
          : _Initials(initials: initials),
    );

    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}

class _Initials extends StatelessWidget {
  final String initials;

  const _Initials({required this.initials});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: GoogleFonts.manrope(
          color: AppColors.primary,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class BalanceBadge extends StatelessWidget {
  final String label;
  final Color color;

  const BalanceBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
