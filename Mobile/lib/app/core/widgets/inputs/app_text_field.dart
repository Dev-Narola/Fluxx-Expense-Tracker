import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flux/app/core/constants/colors.dart';

class AppTextField extends StatelessWidget {
  final String label;
  final String hintText;
  final TextEditingController? controller;
  final IconData? prefixIcon;
  final IconData? suffixIcon;
  final bool obscureText;
  final TextInputType keyboardType;
  final String? initialValue;
  final bool enabled;
  final VoidCallback? onSuffixIconPressed;

  const AppTextField({
    super.key,
    required this.label,
    required this.hintText,
    this.controller,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.initialValue,
    this.enabled = true,
    this.onSuffixIconPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label.toUpperCase(),
            style: GoogleFonts.dmMono(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 2.0,
              color: (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary).withValues(alpha: 0.7),
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          initialValue: initialValue,
          obscureText: obscureText,
          keyboardType: keyboardType,
          // S2: amounts and passwords can't be long-pressed and copied.
          enableInteractiveSelection: !obscureText && keyboardType.index != TextInputType.number.index,
          enabled: enabled,
          style: GoogleFonts.plusJakartaSans(
            color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
            fontSize: 16,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: GoogleFonts.plusJakartaSans(
              color: (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary).withValues(alpha: 0.3),
            ),
            prefixIcon: prefixIcon != null
                ? Icon(
                    prefixIcon,
                    color: (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary).withValues(alpha: 0.4),
                    size: 20,
                  )
                : null,
            suffixIcon: suffixIcon != null
                ? IconButton(
                    icon: Icon(
                      suffixIcon,
                      color: (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary).withValues(alpha: 0.4),
                      size: 20,
                    ),
                    onPressed: onSuffixIconPressed,
                  )
                : null,
            filled: true,
            fillColor: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: isDark ? BorderSide.none : BorderSide(color: AppColors.lightOutline.withValues(alpha: 0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}
