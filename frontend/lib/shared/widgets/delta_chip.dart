import 'package:flutter/material.dart';

import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';

class DeltaChip extends StatelessWidget {
  const DeltaChip({
    super.key,
    required this.label,
    required this.up,
    required this.tint,
    required this.foreground,
  });

  final String label;

  final bool up;
  final Color tint;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${up ? 'Increased' : 'Decreased'} $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
        child: Text(label, style: AppTypography.buttonSmall.copyWith(color: foreground)),
      ),
    );
  }
}
