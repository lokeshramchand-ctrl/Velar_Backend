import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/feature_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/insight.dart';
import '../domain/job.dart';
import '../domain/statement.dart';
import '../domain/statement_analytics.dart';

final selectedPeriodIdProvider = StateProvider<String?>((ref) {
  ref.watch(signedInUserIdProvider);
  return null;
});

final periodsProvider = FutureProvider<List<Statement>>((ref) async {
  final userId = ref.watch(signedInUserIdProvider);
  if (userId == null) return const [];
  final repo = ref.watch(statementsRepositoryProvider);
  final res = await repo.list(page: 1, pageSize: 50, sortBy: 'uploaded_at', sortOrder: 'desc');
  return res.items;
});

final jobSnapshotProvider = FutureProvider.autoDispose.family<Job, String>((ref, jobId) {
  return ref.watch(jobsRepositoryProvider).get(jobId);
});

final jobPollProvider = StreamProvider.autoDispose.family<Job, String>((ref, jobId) {
  return ref.watch(jobsRepositoryProvider).poll(jobId, interval: const Duration(seconds: 2), timeout: const Duration(minutes: 25));
});

final currentPeriodProvider = Provider<Statement?>((ref) {
  final periods = ref.watch(periodsProvider).valueOrNull;
  if (periods == null || periods.isEmpty) return null;

  final selectedId = ref.watch(selectedPeriodIdProvider);
  if (selectedId != null) {
    for (final period in periods) {
      if (period.id == selectedId) return period;
    }
  }

  for (final period in periods) {
    if (period.processingStatus == ProcessingStatus.completed) return period;
  }
  return periods.first;
});

final currentPeriodAnalyticsProvider = FutureProvider<StatementAnalytics?>((ref) async {
  final period = ref.watch(currentPeriodProvider);
  if (period == null || period.processingStatus != ProcessingStatus.completed) return null;
  return ref.watch(statementsRepositoryProvider).analytics(period.id);
});

final currentPeriodInsightsProvider = FutureProvider<List<Insight>>((ref) async {
  final period = ref.watch(currentPeriodProvider);
  if (period == null || period.processingStatus != ProcessingStatus.completed) return const [];
  final response = await ref.watch(statementsRepositoryProvider).insights(period.id);
  return response.insights;
});

final previousPeriodProvider = Provider<Statement?>((ref) {
  final periods = ref.watch(periodsProvider).valueOrNull;
  final current = ref.watch(currentPeriodProvider);
  if (periods == null || current == null) return null;

  final completed = periods.where((p) => p.processingStatus == ProcessingStatus.completed).toList();
  final index = completed.indexWhere((p) => p.id == current.id);
  if (index == -1 || index + 1 >= completed.length) return null;
  return completed[index + 1];
});

final previousPeriodAnalyticsProvider = FutureProvider<StatementAnalytics?>((ref) async {
  final previous = ref.watch(previousPeriodProvider);
  if (previous == null) return null;
  return ref.watch(statementsRepositoryProvider).analytics(previous.id);
});

final inProgressPeriodProvider = Provider<Statement?>((ref) {
  final periods = ref.watch(periodsProvider).valueOrNull;
  if (periods == null) return null;
  for (final period in periods) {
    if (period.processingStatus == ProcessingStatus.pending || period.processingStatus == ProcessingStatus.processing) {
      return period;
    }
  }
  return null;
});
