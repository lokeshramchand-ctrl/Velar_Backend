import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

class ScreenBackHeader extends StatelessWidget {
  const ScreenBackHeader({
    super.key,
    this.title,
    this.centerTitle,
    this.titleStyle,
    this.onBack,
  }) : assert(title == null || centerTitle == null, 'Pass either title or centerTitle, not both.');

  final String? title;
  final String? centerTitle;
  final TextStyle? titleStyle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.text;
    final backButton = IconButton(
      tooltip: 'Back',
      style: IconButton.styleFrom(backgroundColor: AppColors.surface2, fixedSize: const Size(44, 44)),
      icon: Icon(Icons.arrow_back_rounded, size: 22, color: color),
      onPressed: onBack ?? () => context.pop(),
    );

    if (centerTitle != null) {
      final mutedColor = AppColors.text;
      return Row(
        children: [
          backButton,
          Expanded(
            child: Text(
              centerTitle!,
              textAlign: TextAlign.center,
              style: (titleStyle ?? AppTypography.headline).copyWith(color: mutedColor),
            ),
          ),
          const SizedBox(width: 44),
        ],
      );
    }

    return Row(
      children: [
        backButton,
        if (title != null) ...[
          const SizedBox(width: 12),
          Text(title!, style: (titleStyle ?? AppTypography.headline).copyWith(color: color)),
        ],
      ],
    );
  }
}
