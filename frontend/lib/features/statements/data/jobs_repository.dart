import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/job.dart';

class JobsRepository {
  JobsRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<Job> get(String jobId) async {
    final response = await _apiClient.get<Map<String, dynamic>>('/jobs/$jobId');
    return Job.fromJson(response.data!);
  }

  Stream<Job> poll(
    String jobId, {
    Duration interval = const Duration(seconds: 2),
    Duration? timeout,
    int maxConsecutiveNetworkErrors = 5,
  }) async* {
    final deadline = timeout == null ? null : DateTime.now().add(timeout);
    var networkErrors = 0;
    while (true) {
      final Job job;
      try {
        job = await get(jobId);
        networkErrors = 0;
      } on ApiException catch (e) {
        final transient = e is ApiNetworkException || e.statusCode == 401 || (e.statusCode != null && e.statusCode! >= 500);
        if (!transient || ++networkErrors > maxConsecutiveNetworkErrors) rethrow;
        await Future.delayed(interval);
        continue;
      }
      yield job;
      if (job.status == JobStatus.completed || job.status == JobStatus.failed) return;
      if (deadline != null && DateTime.now().isAfter(deadline)) {
        throw const ApiNetworkException('This is taking longer than expected. Check back in a few minutes.');
      }
      await Future.delayed(interval);
    }
  }
}
