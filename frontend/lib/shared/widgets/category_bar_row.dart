import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'category_icon.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/motion.dart';

class CategoryBarRow extends StatelessWidget {
  const CategoryBarRow({
    super.key,
    required this.name,
    required this.amountLabel,
    required this.percentOfTotal,
    required this.relativeWidthFraction,
    required this.color,
    this.trendCaption,
    this.onTap,
  });

  final String name;
  final String amountLabel;
  final int percentOfTotal;
  final double relativeWidthFraction;
  final Color color;
  final String? trendCaption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.field),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            CategoryIconTile(category: name),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.label.copyWith(color: AppColors.text)),
                      ),
                      const SizedBox(width: 8),
                      Text(amountLabel, style: AppTypography.amountSmall.copyWith(color: AppColors.text)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Container(
                      height: 6,
                      color: AppColors.surface3,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: relativeWidthFraction.clamp(0, 1),
                        child: Container(color: color)
                            .animateIn(context)
                            .scaleX(begin: 0, end: 1, alignment: Alignment.centerLeft, duration: 420.ms, curve: const Cubic(0.2, 0.8, 0.2, 1)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    trendCaption == null ? '$percentOfTotal% of spending' : '$percentOfTotal% of spending  ·  $trendCaption',
                    style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
