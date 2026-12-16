import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/motion.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.cta});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? cta;

  @override
  Widget build(BuildContext context) {
    final onSurface = AppColors.text;
    final onSurfaceMuted = AppColors.textMuted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(AppRadius.card - 4)),
              child: Icon(icon, size: 28, color: AppColors.accent),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: AppTypography.titleSmall.copyWith(color: onSurface)),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(subtitle!, textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: onSurfaceMuted)),
              ),
            ],
            if (cta != null) ...[
              const SizedBox(height: 22),
              cta!,
            ],
          ],
        ),
      ),
    ).animateIn(context).fadeIn(duration: 280.ms).moveY(begin: 8, end: 0, duration: 280.ms, curve: Curves.easeOut);
  }
}
