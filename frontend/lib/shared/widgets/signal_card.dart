import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../features/statements/domain/insight.dart';
import 'app_buttons.dart';
import '../../core/theme/motion.dart';

enum SignalKind { watch, good, context }

extension SignalKindFromSeverity on InsightSeverity {
  SignalKind get signalKind => switch (this) {
        InsightSeverity.warning => SignalKind.watch,
        InsightSeverity.positive => SignalKind.good,
        InsightSeverity.info => SignalKind.context,
      };
}

class SignalCard extends StatelessWidget {
  const SignalCard({
    super.key,
    required this.kind,
    required this.subtype,
    required this.body,
    this.evidence,
    this.ctaLabel,
    this.onCta,
    this.entranceDelayMs = 0,
    this.divider = false,
  });

  final SignalKind kind;
  final String subtype;
  final String body;
  final String? evidence;
  final String? ctaLabel;
  final VoidCallback? onCta;
  final int entranceDelayMs;

  final bool divider;

  (Color ink, String label, IconData icon) get _style => switch (kind) {
        SignalKind.watch => (AppColors.amber, 'Watch', Icons.north_east_rounded),
        SignalKind.good => (AppColors.accent, 'Good news', Icons.savings_outlined),
        SignalKind.context => (AppColors.sky, 'Context', Icons.lightbulb_outline_rounded),
      };

  static String humanize(String type) {
    final words = type.replaceAll(RegExp(r'[_\-]+'), ' ').trim().toLowerCase();
    return words.isEmpty ? '' : words[0].toUpperCase() + words.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final (ink, label, icon) = _style;
    final subtitle = humanize(subtype);
    final card = Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        border: divider ? Border(top: BorderSide(color: AppColors.hairline)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: label, style: AppTypography.captionStrong.copyWith(color: ink)),
                    if (subtitle.isNotEmpty) TextSpan(text: '  ·  $subtitle', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(body, style: AppTypography.bodyLarge.copyWith(color: AppColors.text)),
          if (evidence != null) ...[
            const SizedBox(height: 8),
            Text(evidence!, style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted)),
          ],
          if (ctaLabel != null && onCta != null) TextActionLink(label: '$ctaLabel  →', onPressed: onCta!, color: AppColors.accentDim),
        ],
      ),
    );

    return card
        .animateIn(context, delay: entranceDelayMs.ms)
        .fadeIn(duration: 240.ms)
        .moveY(begin: 6, end: 0, duration: 240.ms, curve: Curves.easeOut);
  }
}
