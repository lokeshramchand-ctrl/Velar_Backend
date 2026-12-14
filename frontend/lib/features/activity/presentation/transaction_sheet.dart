import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/feature_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/avatar_chip.dart';
import '../../../shared/widgets/bottom_sheet_scaffold.dart';
import '../../../shared/widgets/signal_card.dart';
import '../../statements/domain/transaction.dart';
import '../../statements/presentation/period_providers.dart';
import '../domain/explain_outcome.dart';

Future<void> showTransactionSheet(BuildContext context, Transaction transaction) {
  return showVelarSheet<void>(context, child: _TransactionSheetBody(transaction: transaction));
}

class _TransactionSheetBody extends ConsumerStatefulWidget {
  const _TransactionSheetBody({required this.transaction});
  final Transaction transaction;

  @override
  ConsumerState<_TransactionSheetBody> createState() => _TransactionSheetBodyState();
}

class _TransactionSheetBodyState extends ConsumerState<_TransactionSheetBody> {
  bool _explainLoading = false;
  ExplainOutcome? _explainOutcome;

  Future<void> _requestExplanation() async {
    setState(() => _explainLoading = true);
    try {
      final outcome = await ref.read(explainRepositoryProvider).explain(
            transactionText: _explainTransactionText(widget.transaction),
          );
      setState(() => _explainOutcome = outcome);
    } catch (_) {
      setState(() => _explainOutcome = const ExplainOutcome.unavailable("Couldn't reach the explanation service."));
    } finally {
      if (mounted) setState(() => _explainLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final txn = widget.transaction;
    final period = ref.watch(currentPeriodProvider);
    final isUnusual = txn.status != TransactionStatus.success;
    final avatarLetter = (txn.merchant?.isNotEmpty ?? false) ? txn.merchant![0].toUpperCase() : '?';
    final color = AppColors.forCategory(txn.category ?? '');
    final explanation = _categoryExplanation(txn);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AvatarChip(initials: avatarLetter, size: 48, radius: AppRadius.field, backgroundColor: color.withValues(alpha: AppColors.isDark ? 0.2 : 0.12), foregroundColor: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(txn.merchant ?? 'Unknown merchant', style: AppTypography.headline.copyWith(color: AppColors.text)),
                  const SizedBox(height: 2),
                  Text(formatFullTimestamp(txn.timestamp), style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
                '${txn.transactionType == TransactionType.debit ? '−' : '+'}${formatCurrency(txn.amount.abs())}',
                maxLines: 1,
                style: AppTypography.titleSmall.copyWith(color: txn.transactionType == TransactionType.credit ? AppColors.accent : AppColors.text),
            ),
          ],
        ),
        if (isUnusual) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(color: AppColors.amberTint, borderRadius: BorderRadius.circular(AppRadius.field)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, size: 18, color: AppColors.amberInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This transaction is marked ${txn.status.name} by the statement - not a normal completed payment.',
                    style: AppTypography.bodySmall.copyWith(color: AppColors.amberInk),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(border: Border.all(color: AppColors.hairline), borderRadius: BorderRadius.circular(AppRadius.card)),
          child: Column(
            children: [
              _detailRow(
                'Category',
                txn.category ?? 'Uncategorized',
              ),
              if (txn.referenceNumber != null) _detailRow('UPI transaction ID', txn.referenceNumber!, mono: true),
              if (txn.bank != null || txn.accountLast4 != null) _detailRow('Paid by', '${txn.bank ?? ''}${txn.accountLast4 != null ? ' ···${txn.accountLast4}' : ''}'.trim(), mono: true),
              if (period != null) _detailRow('Period', formatPeriodRange(period.periodStart, period.periodEnd), isLast: true),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppRadius.card)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16, color: AppColors.accent),
                  const SizedBox(width: 8),
                  Text('Why this category', style: AppTypography.captionStrong.copyWith(color: AppColors.accent)),
                  const Spacer(),
                  Text(SignalCard.humanize(explanation.label), style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                explanation.body,
                style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ExplainPanel(
          loading: _explainLoading,
          outcome: _explainOutcome,
          onRequest: txn.transactionType == TransactionType.credit ? null : _requestExplanation,
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value, {Widget? trailing, bool mono = false, bool isLast = false}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(border: isLast ? null : Border(bottom: BorderSide(color: AppColors.hairline))),
      child: Row(
        children: [
          Text(label, style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted)),
          const Spacer(),
          ?trailing,
          if (trailing == null)
            Text(value, style: (mono ? AppTypography.bodySmall : AppTypography.label).copyWith(color: AppColors.text)),
        ],
      ),
    );
  }
}

/// Free-text description POST /v1/explain grounds its retrieval on
/// (routers/rag.py's `transaction_text` field) - not a transaction id, since
/// the endpoint has no per-user scoping and works purely from the text.
String _explainTransactionText(Transaction txn) {
  final amount = formatCurrency(txn.amount.abs());
  final when = formatFullTimestamp(txn.timestamp);
  final merchant = txn.merchant ?? 'an unknown payee';
  if (txn.transactionType == TransactionType.credit) {
    return 'Received $amount from $merchant on $when.';
  }
  final category = txn.category ?? 'Uncategorized';
  return 'Paid $amount to $merchant on $when, categorized as $category.';
}

/// A deeper, grounded explanation on top of "Why this category" - fetched
/// on demand (never auto, see explain_repository.dart) since it costs a
/// rate-limited LLM call. Deliberately a separate, additive panel rather
/// than replacing "Why this category": that card is already shipped and
/// instant; this one is richer but slower and can come back empty.
class _ExplainPanel extends StatelessWidget {
  const _ExplainPanel({required this.loading, required this.outcome, required this.onRequest});

  final bool loading;
  final ExplainOutcome? outcome;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    if (outcome == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: loading ? null : onRequest,
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          child: loading
              ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentDim))
              : Text('Ask for a deeper explanation', style: AppTypography.buttonSmall.copyWith(color: AppColors.accentDim)),
        ),
      );
    }

    if (!outcome!.isAvailable) {
      return Text(outcome!.unavailableReason!, style: AppTypography.caption.copyWith(color: AppColors.textMuted));
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.hairline.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Grounded explanation', style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted)),
              const Spacer(),
              if (outcome!.confidence != null)
                Text(outcome!.confidence!, style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text(outcome!.explanation!, style: AppTypography.caption.copyWith(color: AppColors.text, height: 1.5)),
        ],
      ),
    );
  }
}

/// The "Why this category" card's label and sentence, chosen from how the
/// backend actually decided the category (Transaction.categorizationConfidence)
/// so the card never claims more certainty than there was.
({String label, String body}) _categoryExplanation(Transaction txn) {
  final category = txn.category ?? 'Uncategorized';
  final payee = txn.merchant ?? 'this payee';
  final confidence = txn.categorizationConfidence;

  if (txn.transactionType == TransactionType.credit) {
    return (label: 'INCOMING', body: 'Money you received from $payee. Incoming payments are always filed under Income.');
  }
  if (category == 'Uncategorized' || confidence == 0) {
    return (
      label: 'NOT MATCHED',
      body: "Velar doesn't recognise $payee as a merchant or a type of business, so this is left uncategorized "
          "rather than guessed. Use Wrong category to teach it - every $payee payment updates with it.",
    );
  }
  if (confidence != null && confidence < 0.9) {
    return (
      label: 'BEST GUESS',
      body: '$payee isn\'t a known merchant, but its name suggests a $category business. '
          'This is a best guess - if it\'s off, use Wrong category.',
    );
  }
  if (confidence != null) {
    return (label: 'KNOWN MERCHANT', body: 'Filed under $category because $payee is a known merchant, or because you corrected it.');
  }
  return (label: 'MERCHANT-BASED', body: 'Filed under $category for $payee.');
}
