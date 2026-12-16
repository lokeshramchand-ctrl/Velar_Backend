import 'package:dio/dio.dart';

sealed class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int? statusCode;
  final String message;

  @override
  String toString() => message;
}

final class ApiHttpException extends ApiException {
  const ApiHttpException({
    required int statusCode,
    required String detail,
    this.requestId,
    this.validationErrors,
  }) : super(statusCode, detail);

  final String? requestId;
  final List<ApiValidationError>? validationErrors;
}

final class ApiValidationError {
  const ApiValidationError({required this.loc, required this.msg, required this.type});
  final List<String> loc;
  final String msg;
  final String type;

  factory ApiValidationError.fromJson(Map<String, dynamic> json) => ApiValidationError(
        loc: (json['loc'] as List? ?? const []).map((e) => e.toString()).toList(),
        msg: json['msg']?.toString() ?? '',
        type: json['type']?.toString() ?? '',
      );
}

final class ApiPayloadTooLargeException extends ApiException {
  const ApiPayloadTooLargeException(String message) : super(413, message);
}

final class ApiRateLimitException extends ApiException {
  const ApiRateLimitException(String message, {this.retryAfterSeconds}) : super(429, message);
  final int? retryAfterSeconds;
}

final class ApiNetworkException extends ApiException {
  const ApiNetworkException(String message) : super(null, message);
}

final class ApiSessionExpiredException extends ApiException {
  const ApiSessionExpiredException([String message = 'Your session has expired. Please sign in again.'])
      : super(401, message);
}

String? _errorDetail(Object? data) {
  if (data is! Map) return null;
  final error = data['error'];
  if (error is Map) return error['detail']?.toString();
  return (error ?? data['detail'])?.toString();
}

ApiException apiExceptionFromDioError(DioException error) {
  final response = error.response;
  if (response == null) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const ApiNetworkException('The request timed out. Check your connection and try again.');
    }
    if (error.type == DioExceptionType.connectionError) {
      return const ApiNetworkException("Couldn't reach Velar. Check your connection and try again.");
    }
    return ApiNetworkException(error.message ?? 'Something went wrong.');
  }

  final status = response.statusCode ?? 0;
  final data = response.data;

  if (status == 413) {
    return ApiPayloadTooLargeException(_errorDetail(data) ?? 'This file is too large.');
  }

  if (status == 429) {
    final retryAfter = response.headers.value('Retry-After');
    return ApiRateLimitException(
      _errorDetail(data) ?? "You're doing that too often. Try again shortly.",
      retryAfterSeconds: retryAfter == null ? null : int.tryParse(retryAfter),
    );
  }

  if (data is Map && data['error'] is Map) {
    final envelope = data['error'] as Map;
    final rawErrors = envelope['errors'];
    return ApiHttpException(
      statusCode: status,
      detail: envelope['detail']?.toString() ?? 'Something went wrong.',
      requestId: envelope['request_id']?.toString(),
      validationErrors: rawErrors is List
          ? rawErrors.whereType<Map<String, dynamic>>().map(ApiValidationError.fromJson).toList()
          : null,
    );
  }

  return ApiHttpException(statusCode: status, detail: 'Something went wrong. (HTTP $status)');
}
