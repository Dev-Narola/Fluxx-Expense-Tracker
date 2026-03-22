import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/constants/colors.dart';
import '../../core/constants/dimens.dart';
import 'flux_card.dart';

class ShimmerLoader extends StatelessWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const ShimmerLoader({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceContainer,
      highlightColor: AppColors.surfaceContainerHigh,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: borderRadius ?? BorderRadius.circular(AppDimens.radiusSm),
        ),
      ),
    );
  }
}

class LedgerListShimmer extends StatelessWidget {
  final int itemCount;

  const LedgerListShimmer({super.key, this.itemCount = 5});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: AppDimens.sm),
      itemBuilder: (_, __) => FluxCard(
        child: Row(
          children: [
            const ShimmerLoader(
              width: 48,
              height: 48,
              borderRadius: BorderRadius.all(Radius.circular(24)),
            ),
            const SizedBox(width: AppDimens.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerLoader(width: double.infinity, height: 16),
                  const SizedBox(height: AppDimens.xs),
                  ShimmerLoader(width: MediaQuery.of(context).size.width * 0.3, height: 12),
                ],
              ),
            ),
            const SizedBox(width: AppDimens.xl),
            const ShimmerLoader(width: 60, height: 20),
          ],
        ),
      ),
    );
  }
}
