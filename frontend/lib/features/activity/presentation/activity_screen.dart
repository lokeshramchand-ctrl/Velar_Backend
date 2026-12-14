import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/category_icon.dart';
import '../../../shared/widgets/choice_pill.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_retry.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/velar_list_row.dart';
import 'transaction_sheet.dart';
import '../../statements/domain/statement.dart';
import '../../statements/domain/transaction.dart';
import '../../statements/presentation/period_providers.dart';
import 'activity_controller.dart';
import '../../../core/theme/motion.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels > _scrollController.position.maxScrollExtent - 400) {
        ref.read(activityControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activityAsync = ref.watch(activityControllerProvider);
    final period = ref.watch(currentPeriodProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _StickyHeader(searchController: _searchController, period: period),
            Expanded(
              child: activityAsync.when(
                loading: () => ListView.builder(
                  padding: EdgeInsets.fromLTRB(AppSpacing.gutter, 8, AppSpacing.gutter, AppSpacing.navClearance + MediaQuery.of(context).padding.bottom),
                  itemCount: 8,
                  itemBuilder: (context, index) => const SkeletonListRow(),
                ),
                error: (e, _) => ErrorRetry(onRetry: () => ref.invalidate(activityControllerProvider)),
                data: (state) {
                  if (period == null) return const SizedBox.shrink();
                  if (state.transactions.isEmpty) {
                    return const EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No transactions match these filters',
                      subtitle: 'Try clearing the search or filter chips above.',
                    );
                  }
                  final groups = _groupByDay(state.transactions);
                  return RefreshIndicator(
                    color: AppColors.accent,
                    onRefresh: () => ref.refresh(activityControllerProvider.future),
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: EdgeInsets.fromLTRB(AppSpacing.gutter, 8, AppSpacing.gutter, AppSpacing.navClearance + MediaQuery.of(context).padding.bottom),
                      itemCount: groups.length + (state.isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= groups.length) return const SkeletonListRow();
                        final group = groups[index];
                        final dayTotal = group.transactions.fold<double>(
                          0,
                          (sum, t) => sum + (t.transactionType == TransactionType.debit ? -t.amount : t.amount),
                        );
                        final column = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(0, 22, 0, 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(formatDayHeader(group.day), style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted)),
                                  Text(
                                    formatCurrency(dayTotal, forceSign: dayTotal > 0),
                                    style: AppTypography.captionStrong.copyWith(color: dayTotal > 0 ? AppColors.accentDim : AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            // A plain hairline-divided list - the day header groups it, no box needed.
                            for (final (i, txn) in group.transactions.indexed) ...[
                              if (i > 0) Divider(height: 1, indent: 56, color: AppColors.hairline),
                              VelarListRow(
                                avatarInitials: (txn.merchant?.isNotEmpty ?? false) ? txn.merchant![0].toUpperCase() : '?',
                                avatarTint: AppColors.forCategory(txn.category ?? '').withValues(alpha: AppColors.isDark ? 0.2 : 0.12),
                                avatarInk: AppColors.forCategory(txn.category ?? ''),
                                title: txn.merchant ?? 'Unknown merchant',
                                subtitle: '${formatTime12h(txn.timestamp)} · ${txn.category ?? 'Uncategorized'}',
                                trailingAmount: '${txn.transactionType == TransactionType.debit ? '−' : '+'}${formatCurrency(txn.amount.abs())}',
                                trailingAmountColor: txn.transactionType == TransactionType.credit ? AppColors.accentDim : null,
                                badgeLabel: txn.status != TransactionStatus.success ? txn.status.name.toUpperCase() : null,
                                onTap: () => showTransactionSheet(context, txn),
                              ),
                            ],
                          ],
                        );
                        return column
                            .animateIn(context, delay: (index.clamp(0, 6) * 40).ms)
                            .fadeIn(duration: 220.ms)
                            .moveY(begin: 6, end: 0, duration: 220.ms, curve: Curves.easeOut);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_DayGroup> _groupByDay(List<Transaction> transactions) {
    final groups = <_DayGroup>[];
    for (final txn in transactions) {
      final day = DateTime(txn.timestamp.year, txn.timestamp.month, txn.timestamp.day);
      if (groups.isNotEmpty && groups.last.day == day) {
        groups.last.transactions.add(txn);
      } else {
        groups.add(_DayGroup(day: day, transactions: [txn]));
      }
    }
    return groups;
  }
}

class _DayGroup {
  _DayGroup({required this.day, required this.transactions});
  final DateTime day;
  final List<Transaction> transactions;
}

class _StickyHeader extends ConsumerWidget {
  const _StickyHeader({required this.searchController, required this.period});
  final TextEditingController searchController;
  final Statement? period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Narrowed to just the fields this header renders, so appending a page
    // of transactions during infinite scroll (which changes `.transactions`
    // but not these) doesn't rebuild the search field/filter chips.
    final headerState = ref.watch(
      activityControllerProvider.select(
        (async) => (
          total: async.valueOrNull?.total,
          typeFilter: async.valueOrNull?.typeFilter,
          category: async.valueOrNull?.category,
          sortByAmount: async.valueOrNull?.sortByAmount,
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 14, AppSpacing.gutter, 12),
      decoration: BoxDecoration(
        color: AppColors.bg.withValues(alpha: 0.92),
        border: Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Activity', style: AppTypography.title.copyWith(color: AppColors.text)),
              Text('${headerState.total ?? period?.transactionCount ?? 0} transactions', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppRadius.field)),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 20, color: AppColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    style: AppTypography.body.copyWith(color: AppColors.text),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: 'Search merchant, amount, UPI ID',
                      hintStyle: AppTypography.body.copyWith(color: AppColors.textFaint),
                    ),
                    onSubmitted: (value) => ref.read(activityControllerProvider.notifier).setMerchantQuery(value.trim()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoicePill(
                  label: 'All',
                  selected: headerState.typeFilter == null,
                  onTap: () => ref.read(activityControllerProvider.notifier).setTypeFilter(null),
                ),
                const SizedBox(width: 8),
                ChoicePill(
                  label: 'Money out',
                  selected: headerState.typeFilter == TransactionType.debit,
                  onTap: () => ref.read(activityControllerProvider.notifier).setTypeFilter(TransactionType.debit),
                ),
                const SizedBox(width: 8),
                ChoicePill(
                  label: 'Money in',
                  selected: headerState.typeFilter == TransactionType.credit,
                  onTap: () => ref.read(activityControllerProvider.notifier).setTypeFilter(TransactionType.credit),
                ),
                const SizedBox(width: 8),
                ChoicePill(
                  label: headerState.category ?? 'Category',
                  trailingIcon: Icons.expand_more_rounded,
                  selected: headerState.category != null,
                  onTap: () => _pickCategory(context, ref),
                ),
                const SizedBox(width: 8),
                ChoicePill(
                  label: 'Largest first',
                  trailingIcon: Icons.swap_vert_rounded,
                  selected: headerState.sortByAmount ?? false,
                  onTap: () => ref.read(activityControllerProvider.notifier).toggleAmountSort(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCategory(BuildContext context, WidgetRef ref) async {
    final analytics = ref.read(currentPeriodAnalyticsProvider).valueOrNull;
    final categories = analytics?.categoryBreakdown.map((e) => e.category).toList() ?? [];
    final selected = await showModalBottomSheet<String?>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            ListTile(
              leading: Icon(Icons.apps_rounded, color: AppColors.textMuted),
              title: Text('All categories', style: AppTypography.label.copyWith(color: AppColors.text)),
              onTap: () => Navigator.of(context).pop(),
            ),
            for (final category in categories)
              ListTile(
                leading: CategoryIconTile(category: category, size: 36),
                title: Text(category, style: AppTypography.label.copyWith(color: AppColors.text)),
                onTap: () => Navigator.of(context).pop(category),
              ),
          ],
        ),
      ),
    );
    ref.read(activityControllerProvider.notifier).setCategory(selected);
  }
}
