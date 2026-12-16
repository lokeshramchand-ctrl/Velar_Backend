import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import 'app_buttons.dart';

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.onRetry, this.message});

  final VoidCallback onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final onSurfaceMuted = AppColors.textMuted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 28, color: onSurfaceMuted),
            const SizedBox(height: 12),
            Text(message ?? 'Something went wrong.', textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: onSurfaceMuted)),
            const SizedBox(height: 16),
            PrimaryPillButton(label: 'Retry', expand: false, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
