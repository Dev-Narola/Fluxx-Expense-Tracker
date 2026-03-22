import 'package:flutter/material.dart';
import '../../core/constants/colors.dart';
import '../../core/constants/dimens.dart';

class FluxCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final bool hasBorder;

  const FluxCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDimens.md),
    this.onTap,
    this.backgroundColor,
    this.hasBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
        border: hasBorder
            ? Border.all(color: AppColors.outlineVariant, width: 1)
            : null,
      ),
      child: child,
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimens.radiusLg),
          child: content,
        ),
      );
    }

    return content;
  }
}
