import 'package:flutter/material.dart';

import '../../core/theme/app_typography.dart';

class MicroBadge extends StatelessWidget {
  const MicroBadge({super.key, required this.label, required this.tint, required this.foreground});

  final String label;
  final Color tint;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: AppTypography.badge.copyWith(color: foreground)),
    );
  }
}
