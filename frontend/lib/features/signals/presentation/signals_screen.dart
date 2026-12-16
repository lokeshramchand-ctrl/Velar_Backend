import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/choice_pill.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_retry.dart';
import '../../../shared/widgets/signal_card.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../statements/domain/insight.dart';
import '../../statements/domain/statement_analytics.dart';
import '../../statements/presentation/period_providers.dart';

enum _SignalFilter { all, watch, good }

class SignalsScreen extends ConsumerStatefulWidget {
  const SignalsScreen({super.key});

  @override
  ConsumerState<SignalsScreen> createState() => _SignalsScreenState();
}

class _SignalsScreenState extends ConsumerState<SignalsScreen> {
  _SignalFilter _filter = _SignalFilter.all;

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(currentPeriodProvider);
    final analyticsAsync = ref.watch(currentPeriodAnalyticsProvider);
    final insightsAsync = ref.watch(currentPeriodInsightsProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(AppSpacing.gutter, 12, AppSpacing.gutter, AppSpacing.navClearance + MediaQuery.of(context).padding.bottom),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Signals', style: AppTypography.title.copyWith(color: AppColors.text)),
                if (period != null)
                  Text(formatPeriodRange(period.periodStart, period.periodEnd), style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
              ],
            ),
            const SizedBox(height: 20),
            analyticsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => const SizedBox.shrink(),
              data: (analytics) {
                if (analytics == null) return const SizedBox.shrink();
                final sorted = [...analytics.spendingBreakdown]..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
                final top = sorted.take(2).map((e) => e.category).join(' and ');
                final share = analytics.totalSpend == 0 ? 0 : (sorted.take(2).fold<double>(0, (m, e) => m + e.totalAmount) / analytics.totalSpend * 100).round();
                return Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.accentTint,
                    borderRadius: BorderRadius.circular(AppRadius.card + 4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.accent),
                          const SizedBox(width: 8),
                          Text('This period in one line', style: AppTypography.captionStrong.copyWith(color: AppColors.accent)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(
                          style: AppTypography.bodyLarge.copyWith(color: AppColors.text),
                          children: [
                            const TextSpan(text: 'You spent '),
                            TextSpan(text: formatCurrency(analytics.totalSpend), style: AppTypography.amount.copyWith(color: AppColors.text)),
                            const TextSpan(text: ' and received '),
                            TextSpan(text: formatCurrency(analytics.totalIncome), style: AppTypography.amount.copyWith(color: AppColors.text)),
                            const TextSpan(text: '.'),
                            if (sorted.isNotEmpty) TextSpan(text: ' $top ${sorted.length > 1 ? 'are' : 'is'} $share% of your spending.'),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            insightsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => const SizedBox.shrink(),
              data: (insights) {
                final watchCount = insights.where((i) => i.severity == InsightSeverity.warning).length;
                final goodCount = insights.where((i) => i.severity == InsightSeverity.positive).length;
                return Wrap(
                  spacing: 8,
                  children: [
                    ChoicePill(label: 'All · ${insights.length}', selected: _filter == _SignalFilter.all, onTap: () => setState(() => _filter = _SignalFilter.all)),
                    ChoicePill(label: 'Watch · $watchCount', selected: _filter == _SignalFilter.watch, onTap: () => setState(() => _filter = _SignalFilter.watch)),
                    ChoicePill(label: 'Good news · $goodCount', selected: _filter == _SignalFilter.good, onTap: () => setState(() => _filter = _SignalFilter.good)),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            insightsAsync.when(
              loading: () => Column(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    const SkeletonBox(width: double.infinity, height: 96, radius: 16),
                    if (i != 2) const SizedBox(height: 12),
                  ],
                ],
              ),
              error: (e, _) => ErrorRetry(message: 'Could not load signals.', onRetry: () => ref.invalidate(currentPeriodInsightsProvider)),
              data: (insights) {
                final filtered = insights.where((i) {
                  return switch (_filter) {
                    _SignalFilter.all => true,
                    _SignalFilter.watch => i.severity == InsightSeverity.warning,
                    _SignalFilter.good => i.severity == InsightSeverity.positive,
                  };
                }).toList();
                if (filtered.isEmpty) {
                  return const EmptyState(
                    
                    icon: Icons.auto_awesome_outlined,
                    title: 'No signals in this filter yet',
                    subtitle: 'Switch filters or check back after your next statement.',
                  );
                }
                return Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++)
                      SignalCard(
                        divider: i > 0,
                        kind: filtered[i].severity.signalKind,
                        subtype: filtered[i].type,
                        body: filtered[i].message,
                        entranceDelayMs: i * 60,
                        ctaLabel: filtered[i].type.toUpperCase().contains('RECUR') ? 'Open' : null,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              "Signals are written from your computed analytics only. If a figure isn't in your statement, Velar won't claim it.",
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
