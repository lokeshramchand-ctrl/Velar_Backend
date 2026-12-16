import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import 'avatar_chip.dart';
import 'micro_badge.dart';

class VelarListRow extends StatelessWidget {
  const VelarListRow({
    super.key,
    required this.avatarInitials,
    required this.avatarTint,
    required this.avatarInk,
    required this.title,
    required this.subtitle,
    required this.trailingAmount,
    this.trailingAmountColor,
    this.badgeLabel,
    this.onTap,
    this.avatarGradient,
  });

  final String avatarInitials;
  final Color avatarTint;
  final Color avatarInk;
  final Gradient? avatarGradient;
  final String title;
  final String subtitle;
  final String trailingAmount;
  final Color? trailingAmountColor;
  final String? badgeLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = AppColors.text;
    final onSurfaceFaint = AppColors.textFaint;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.field),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            AvatarChip(
              initials: avatarInitials,
              size: 42,
              radius: AppRadius.field,
              backgroundColor: avatarTint,
              foregroundColor: avatarInk,
              gradient: avatarGradient,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: AppTypography.label.copyWith(color: onSurface), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(subtitle, style: AppTypography.caption.copyWith(color: onSurfaceFaint), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(trailingAmount, style: AppTypography.amountSmall.copyWith(color: trailingAmountColor ?? onSurface)),
                if (badgeLabel != null) ...[
                  const SizedBox(height: 4),
                  MicroBadge(label: badgeLabel!, tint: AppColors.amberTint, foreground: AppColors.amberInk),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
