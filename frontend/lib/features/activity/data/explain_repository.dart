import '../../../core/network/api_client.dart';
import '../domain/explain_outcome.dart';

class ExplainRepository {
  ExplainRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<ExplainOutcome> explain({
    required String transactionText,
    String? targetQuestion,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/v1/explain',
      data: {
        'transaction_text': transactionText,
        'target_question': ?targetQuestion,
      },
    );
    return ExplainOutcome.fromJson(response.data!);
  }
}
