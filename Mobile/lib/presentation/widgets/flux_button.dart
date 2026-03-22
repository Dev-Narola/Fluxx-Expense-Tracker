import 'package:flutter/material.dart';
import '../../core/constants/colors.dart';
import '../../core/constants/dimens.dart';

enum FluxButtonVariant { primary, secondary, outline, text }

class FluxButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final FluxButtonVariant variant;
  final bool isLoading;
  final Widget? icon;
  final double? width;
  final EdgeInsetsGeometry? padding;

  const FluxButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = FluxButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.width,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buttonContent = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                variant == FluxButtonVariant.primary
                    ? AppColors.onPrimary
                    : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: AppDimens.sm),
        ] else if (icon != null) ...[
          icon!,
          const SizedBox(width: AppDimens.sm),
        ],
        Text(label),
      ],
    );

    Widget button;
    switch (variant) {
      case FluxButtonVariant.primary:
        button = ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: theme.elevatedButtonTheme.style?.copyWith(
            padding: WidgetStateProperty.all(padding),
          ),
          child: buttonContent,
        );
        break;
      case FluxButtonVariant.secondary:
        button = ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.surfaceContainerHigh,
            foregroundColor: AppColors.textPrimary,
            padding: padding,
          ),
          child: buttonContent,
        );
        break;
      case FluxButtonVariant.outline:
        button = OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: theme.outlinedButtonTheme.style?.copyWith(
            padding: WidgetStateProperty.all(padding),
          ),
          child: buttonContent,
        );
        break;
      case FluxButtonVariant.text:
        button = TextButton(
          onPressed: isLoading ? null : onPressed,
          style: theme.textButtonTheme.style?.copyWith(
            padding: WidgetStateProperty.all(padding),
          ),
          child: buttonContent,
        );
        break;
    }

    if (width != null) {
      return SizedBox(width: width, child: button);
    }
    return button;
  }
}
