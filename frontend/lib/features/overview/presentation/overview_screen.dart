import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../statements/domain/statement_analytics.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../shared/widgets/category_bar_row.dart';
import '../../../shared/widgets/delta_chip.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_retry.dart';
import '../../../shared/widgets/period_pill.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/signal_card.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_state.dart';
import '../../statements/domain/job.dart';
import '../../statements/domain/statement.dart';
import '../../statements/presentation/period_providers.dart';
import '../../signals/presentation/unusual_spend_alert.dart';
import 'period_switcher_sheet.dart';

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  bool _categoriesExpanded = false;

  @override
  Widget build(BuildContext context) {
    final periodsAsync = ref.watch(periodsProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: periodsAsync.when(
        loading: () => const _OverviewSkeleton(),
        error: (error, _) => ErrorRetry(onRetry: () => ref.invalidate(periodsProvider)),
        data: (periods) {
          final current = ref.watch(currentPeriodProvider);
          if (current == null) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No periods yet',
              subtitle: 'Add your first Google Pay statement to see your overview.',
              cta: PrimaryPillButton(label: 'Add a statement', expand: false, onPressed: () => showPeriodSwitcher(context, ref)),
            );
          }
          if (current.processingStatus != ProcessingStatus.completed) {
            return _ProcessingPlaceholder(period: current);
          }
          return RefreshIndicator(
            color: AppColors.accent,
            onRefresh: () async {
              ref.invalidate(periodsProvider);
              ref.invalidate(currentPeriodAnalyticsProvider);
              ref.invalidate(currentPeriodInsightsProvider);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(period: current),
                  Padding(
                    padding: EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.section, AppSpacing.gutter, AppSpacing.navClearance + MediaQuery.of(context).padding.bottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SignalsPreview(),
                        const SizedBox(height: AppSpacing.section),
                        _CategoryBreakdown(expanded: _categoriesExpanded, onExpand: () => setState(() => _categoriesExpanded = true)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.period});
  final Statement period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(currentPeriodAnalyticsProvider);
    final previousAsync = ref.watch(previousPeriodAnalyticsProvider);
    final authState = ref.watch(authControllerProvider).valueOrNull;
    final initials = switch (authState) {
      AuthAuthenticated(:final user) => user.initials,
      _ => '?',
    };
    final avatarSeed = switch (authState) {
      AuthAuthenticated(:final user) => user.id,
      _ => null,
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.gutter, MediaQuery.of(context).padding.top + 8, AppSpacing.gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PeriodPill(
                label: formatPeriodRange(period.periodStart, period.periodEnd),
                onTap: () => showPeriodSwitcher(context, ref),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: 'Open profile',
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Semantics(
                    button: true,
                    label: 'Open profile',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push('/profile'),
                      child: Center(
                        child: UserAvatar(
                          seed: avatarSeed,
                          initials: initials,
                          size: 40,
                          gradient: LinearGradient(colors: [AppColors.accent, AppColors.accentDim]),
                          foregroundColor: AppColors.accentInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.hairline),
              borderRadius: BorderRadius.circular(AppRadius.card + 4),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Net flow · ${_spanLabel(period)}', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                const SizedBox(height: 8),
                analyticsAsync.when(
                  loading: () => const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 190, height: 44),
                      SizedBox(height: 20),
                      SkeletonBox(width: double.infinity, height: 10, radius: 5),
                      SizedBox(height: 16),
                      SkeletonBox(width: double.infinity, height: 44),
                    ],
                  ),
                  error: (e, _) => Text('Could not load this period’s totals.', style: AppTypography.body.copyWith(color: AppColors.rose)),
                  data: (analytics) {
                    if (analytics == null) return const SizedBox.shrink();
                    final net = analytics.totalIncome - analytics.totalSpend;
                    double? netChange;
                    final previous = previousAsync.valueOrNull;
                    if (previous != null) {
                      final prevNet = previous.totalIncome - previous.totalSpend;
                      // Arrow follows net flow itself; colour says whether that's good.
                      if (prevNet != 0) netChange = (net - prevNet) / prevNet.abs() * 100;
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            Text(formatCurrency(net), style: AppTypography.amountHero.copyWith(color: AppColors.text)),
                            if (netChange != null)
                              DeltaChip(
                                label: '${netChange >= 0 ? '▲' : '▼'} ${netChange.abs().round()}% vs last period',
                                up: netChange >= 0,
                                tint: netChange >= 0 ? AppColors.accentTint : AppColors.roseTint,
                                foreground: netChange >= 0 ? AppColors.accent : AppColors.rose,
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Semantics(
                          label: 'Sent ${formatCurrency(analytics.totalSpend)} of ${formatCurrency(analytics.totalIncome)} received',
                          excludeSemantics: true,
                          child: SizedBox(
                            height: 10,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: analytics.totalSpend.round().clamp(1, 1 << 30),
                                  child: DecoratedBox(decoration: BoxDecoration(color: AppColors.rose, borderRadius: BorderRadius.circular(5))),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  flex: analytics.totalIncome.round().clamp(1, 1 << 30),
                                  child: DecoratedBox(decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(5))),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: _FlowStat(label: 'Sent', glyph: Icons.north_east_rounded, color: AppColors.rose, amount: analytics.totalSpend)),
                            Container(width: 1, height: 40, color: AppColors.hairline),
                            const SizedBox(width: 16),
                            Expanded(child: _FlowStat(label: 'Received', glyph: Icons.south_west_rounded, color: AppColors.accent, amount: analytics.totalIncome)),
                          ],
                        ),
                        if (period.reconciliationOk != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppRadius.field)),
                            child: Row(
                              children: [
                                Icon(
                                  period.reconciliationOk! ? Icons.verified_rounded : Icons.info_outline_rounded,
                                  size: 18,
                                  color: period.reconciliationOk! ? AppColors.accent : AppColors.amber,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    period.reconciliationOk!
                                        ? "Matches the statement's own totals"
                                        : "Doesn't quite match the statement's declared totals",
                                    style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _spanLabel(Statement period) {
    final months = (period.periodEnd.year - period.periodStart.year) * 12 + (period.periodEnd.month - period.periodStart.month) + 1;
    return months <= 1 ? '1 month' : '$months months';
  }
}

class _FlowStat extends StatelessWidget {
  const _FlowStat({required this.label, required this.glyph, required this.color, required this.amount});
  final String label;
  final IconData glyph;
  final Color color;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(glyph, size: 15, color: color),
            const SizedBox(width: 4),
            Text(label, style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
          ],
        ),
        const SizedBox(height: 2),
        Text(formatCurrency(amount), style: AppTypography.amount.copyWith(color: AppColors.text)),
      ],
    );
  }
}

class _SignalsPreview extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insightsAsync = ref.watch(currentPeriodInsightsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          label: 'Signals',
          trailing: TextActionLink(label: 'See all', onPressed: () => context.go('/shell/signals')),
        ),
        const SizedBox(height: 4),
        insightsAsync.when(
          loading: () => const Column(children: [SkeletonBox(width: double.infinity, height: 74, radius: 16), SizedBox(height: 12), SkeletonBox(width: double.infinity, height: 74, radius: 16)]),
          error: (e, _) => Text('Could not load signals. Pull down to try again.', style: AppTypography.body.copyWith(color: AppColors.textMuted)),
          data: (insights) {
            if (insights.isEmpty) {
              return Text('No signals yet for this period.', style: AppTypography.body.copyWith(color: AppColors.textMuted));
            }
            final preview = insights.take(2).toList();
            return Column(
              children: [
                for (var i = 0; i < preview.length; i++) ...[
                  SignalCard(
                    kind: preview[i].severity.signalKind,
                    subtype: preview[i].type,
                    body: preview[i].message,
                    entranceDelayMs: i * 60,
                    divider: i > 0,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CategoryBreakdown extends ConsumerWidget {
  const _CategoryBreakdown({required this.expanded, required this.onExpand});
  final bool expanded;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(currentPeriodAnalyticsProvider);
    final previousAsync = ref.watch(previousPeriodAnalyticsProvider);

    return analyticsAsync.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 4; i++) ...[
              const SkeletonBox(width: double.infinity, height: 34),
              if (i != 3) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
      error: (e, _) => const SizedBox.shrink(),
      data: (analytics) {
        if (analytics == null || analytics.spendingBreakdown.isEmpty) return const SizedBox.shrink();
        final sorted = [...analytics.spendingBreakdown]..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
        final totalOfShown = analytics.totalSpend;
        final maxAmount = sorted.first.totalAmount == 0 ? 1 : sorted.first.totalAmount;
        final visible = expanded ? sorted : sorted.take(4).toList();
        final previousCategories = previousAsync.valueOrNull?.categoryBreakdown;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              label: 'Where it went',
              trailing: Text('${formatCurrency(totalOfShown)} spent', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
            ),
            const SizedBox(height: 4),
            for (final entry in visible)
              CategoryBarRow(
                name: entry.category,
                amountLabel: formatCurrency(entry.totalAmount),
                percentOfTotal: totalOfShown == 0 ? 0 : (entry.totalAmount / totalOfShown * 100).round(),
                relativeWidthFraction: entry.totalAmount / maxAmount,
                color: AppColors.forCategory(entry.category),
                trendCaption: _trendCaption(entry.category, entry.totalAmount, previousCategories),
                onTap: () => context.push('/category/${Uri.encodeComponent(entry.category)}'),
              ),
            if (!expanded && sorted.length > 4) ...[
              const SizedBox(height: 8),
              TextActionLink(label: 'Show ${sorted.length - 4} more categories', onPressed: onExpand),
            ],
          ],
        );
      },
    );
  }

  String? _trendCaption(String category, double current, List<CategoryBreakdownEntry>? previousCategories) {
    if (previousCategories == null) return null;
    final match = previousCategories.firstWhereOrNull((e) => e.category == category);
    if (match == null || match.totalAmount == 0) return null;
    final delta = (current - match.totalAmount) / match.totalAmount * 100;
    final arrow = delta <= 0 ? '↓' : '↑';
    return '$arrow ${delta.abs().round()}% vs last period';
  }
}

class _ProcessingPlaceholder extends ConsumerWidget {
  const _ProcessingPlaceholder({required this.period});
  final Statement period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Follow the job while this is on screen: periodsProvider is a one-shot
    // fetch, so without this the placeholder outlives the analysis itself.
    final jobId = period.currentJobId;
    if (jobId != null) {
      ref.listen(jobPollProvider(jobId), (previous, next) {
        final status = next.valueOrNull?.status;
        if (status == JobStatus.completed && previous?.valueOrNull?.status != JobStatus.completed) {
          alertUnusualSpendIfEnabled(ref, period.id);
        }
        // A poll that ended in an error (deadline, repeated failures) re-reads the period instead of spinning forever.
        if (status == JobStatus.completed || status == JobStatus.failed || next.hasError) ref.invalidate(periodsProvider);
      });
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.accent),
            const SizedBox(height: 20),
            Text("We're still analysing your statement", textAlign: TextAlign.center, style: AppTypography.titleSmall.copyWith(color: AppColors.text)),
            const SizedBox(height: 8),
            Text(period.originalFilename, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
            const SizedBox(height: 20),
            if (period.currentJobId != null)
              PrimaryPillButton(
                label: 'View progress',
                expand: false,
                onPressed: () => context.push('/upload/analysing/${period.currentJobId}'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-page skeleton matching Overview's header/signals/category layout,
/// shown while the initial periods load is in flight.
class _OverviewSkeleton extends StatelessWidget {
  const _OverviewSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.gutter, MediaQuery.of(context).padding.top + 8, AppSpacing.gutter, 0),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SkeletonBox(width: 120, height: 40, radius: 100),
                    Spacer(),
                    SkeletonBox(width: 40, height: 40, radius: 20),
                  ],
                ),
                SizedBox(height: 16),
                SkeletonBox(width: double.infinity, height: 210, radius: 26),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.section, AppSpacing.gutter, AppSpacing.navClearance + MediaQuery.of(context).padding.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: 90, height: 12),
                const SizedBox(height: 12),
                const SkeletonBox(width: double.infinity, height: 74, radius: 16),
                const SizedBox(height: 12),
                const SkeletonBox(width: double.infinity, height: 74, radius: 16),
                const SizedBox(height: 26),
                const SkeletonBox(width: 120, height: 12),
                const SizedBox(height: 16),
                for (var i = 0; i < 4; i++) ...[
                  const SkeletonBox(width: double.infinity, height: 34),
                  if (i != 3) const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
