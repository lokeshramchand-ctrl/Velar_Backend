import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';

class PrimaryPillButton extends StatelessWidget {
  const PrimaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.expand = true,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final button = ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.accentInk,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.55),
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        elevation: 0,
      ).copyWith(overlayColor: _pressOverlay(AppColors.accentInk)),
      child: loading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentInk),
            )
          : Text(label, style: AppTypography.button.copyWith(color: AppColors.accentInk)),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

WidgetStateProperty<Color?> _pressOverlay(Color ink) => WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) return ink.withValues(alpha: 0.14);
      if (states.contains(WidgetState.focused)) return ink.withValues(alpha: 0.12);
      if (states.contains(WidgetState.hovered)) return ink.withValues(alpha: 0.06);
      return null;
    });

class SecondaryPillButton extends StatelessWidget {
  const SecondaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.expand = true,
    required this.foreground,
    required this.borderColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;
  final Color foreground;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        side: BorderSide(color: borderColor, width: 1.5),
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      ).copyWith(overlayColor: _pressOverlay(foreground)),
      child: Text(label, style: AppTypography.button.copyWith(color: foreground)),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class TextActionLink extends StatelessWidget {
  const TextActionLink({super.key, required this.label, required this.onPressed, this.color});

  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Align(
            widthFactor: 1,
            child: Text(label, style: AppTypography.buttonSmall.copyWith(color: color ?? AppColors.accentDim)),
          ),
        ),
      ),
    );
  }
}
