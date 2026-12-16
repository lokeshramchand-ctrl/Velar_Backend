import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class FakeResponse {
  const FakeResponse({required this.statusCode, this.body});

  final int statusCode;
  final Object? body;
}

class FakeHttpClientAdapter implements HttpClientAdapter {
  final Map<String, List<FakeResponse>> _queued = {};
  final List<RequestOptions> requests = [];

  void queue(String method, String path, FakeResponse response) {
    _queued.putIfAbsent(_key(method, path), () => []).add(response);
  }

  String _key(String method, String path) => '${method.toUpperCase()} $path';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final key = _key(options.method, options.path);
    final queue = _queued[key];
    if (queue == null || queue.isEmpty) {
      throw StateError('FakeHttpClientAdapter: no response queued for $key');
    }
    final response = queue.removeAt(0);
    final bodyText = response.body == null ? '' : jsonEncode(response.body);
    return ResponseBody.fromString(
      bodyText,
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
