import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/theme/motion.dart';

import '../../core/theme/app_colors.dart';

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, required this.width, required this.height, this.radius = 10});

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final base = AppColors.skeletonBase;
    final highlight = AppColors.skeletonHighlight;
    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      period: const Duration(milliseconds: 1400),
      enabled: !reduceMotion(context),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(radius)),
      ),
    );
  }
}

class SkeletonListRow extends StatelessWidget {
  const SkeletonListRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.5,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            const SkeletonBox(width: 42, height: 42, radius: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: MediaQuery.of(context).size.width * 0.42, height: 13),
                  const SizedBox(height: 6),
                  SkeletonBox(width: MediaQuery.of(context).size.width * 0.28, height: 11),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
