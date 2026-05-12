import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double? width;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppComponentTheme>()!;
    final isDisabled = onPressed == null || isLoading;

    return SizedBox(
      width: width ?? double.infinity,
      height: tokens.buttonHeight,
      child: ElevatedButton(
        onPressed: isDisabled ? null : onPressed,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: tokens.buttonPadding,
          backgroundColor: tokens.primaryButtonBackground,
          foregroundColor: tokens.primaryButtonForeground,
          disabledBackgroundColor: tokens.primaryButtonDisabledBackground,
          disabledForegroundColor: tokens.primaryButtonDisabledForeground,
          shape: RoundedRectangleBorder(borderRadius: tokens.buttonRadius),
        ),
        child: isLoading
            ? SizedBox(
                width: tokens.loaderSize,
                height: tokens.loaderSize,
                child: CircularProgressIndicator(
                  strokeWidth: tokens.loaderStrokeWidth,
                  color: tokens.primaryButtonForeground,
                ),
              )
            : Text(label, style: tokens.buttonTextStyle),
      ),
    );
  }
}

class AppOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const AppOutlineButton({
    super.key,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppComponentTheme>()!;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        elevation: 0,
        minimumSize: Size.zero,
        backgroundColor: tokens.secondaryButtonBackground,
        foregroundColor: tokens.secondaryButtonForeground,
        disabledForegroundColor: tokens.primaryButtonDisabledForeground,
        padding: tokens.compactButtonPadding,
        side: BorderSide(color: tokens.secondaryButtonBorder),
        shape: RoundedRectangleBorder(borderRadius: tokens.buttonRadius),
      ),
      child: Text(label, style: tokens.compactButtonTextStyle),
    );
  }
}

class AppIconButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const AppIconButton({
    super.key,
    required this.label,
    required this.icon,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppComponentTheme>()!;

    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        elevation: 0,
        minimumSize: Size.zero,
        backgroundColor: tokens.secondaryButtonBackground,
        foregroundColor: tokens.secondaryButtonForeground,
        disabledForegroundColor: tokens.primaryButtonDisabledForeground,
        padding: tokens.compactButtonPadding,
        side: BorderSide(color: tokens.secondaryButtonBorder),
        shape: RoundedRectangleBorder(borderRadius: tokens.buttonRadius),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label, style: tokens.compactButtonTextStyle),
    );
  }
}

class AppDangerButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const AppDangerButton({
    super.key,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppComponentTheme>()!;

    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        elevation: 0,
        minimumSize: Size.zero,
        padding: tokens.buttonPadding,
        backgroundColor: tokens.dangerButtonBackground,
        foregroundColor: tokens.dangerButtonForeground,
        disabledBackgroundColor: tokens.dangerButtonDisabledBackground,
        disabledForegroundColor: tokens.dangerButtonDisabledForeground,
        shape: RoundedRectangleBorder(borderRadius: tokens.buttonRadius),
      ),
      child: Text(label, style: tokens.dangerButtonTextStyle),
    );
  }
}
