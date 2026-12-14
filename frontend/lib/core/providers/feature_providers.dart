import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/activity/data/explain_repository.dart';
import '../../features/statements/data/jobs_repository.dart';
import '../../features/statements/data/statements_repository.dart';
import 'core_providers.dart';

final statementsRepositoryProvider = Provider<StatementsRepository>((ref) {
  return StatementsRepository(apiClient: ref.watch(apiClientProvider));
});

final jobsRepositoryProvider = Provider<JobsRepository>((ref) {
  return JobsRepository(apiClient: ref.watch(apiClientProvider));
});

final explainRepositoryProvider = Provider<ExplainRepository>((ref) {
  return ExplainRepository(apiClient: ref.watch(apiClientProvider));
});
