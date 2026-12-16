import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:velar/core/network/api_client.dart';
import 'package:velar/core/network/api_exception.dart';
import 'package:velar/core/storage/token_storage.dart';
import 'package:velar/features/auth/data/auth_repository.dart';

import '../../support/fake_http_client_adapter.dart';
import '../../support/fake_secure_storage_platform.dart';

void main() {
  late FakeHttpClientAdapter adapter;
  late TokenStorage tokenStorage;
  late AuthRepository repository;

  setUp(() {
    FlutterSecureStoragePlatform.instance = FakeSecureStoragePlatform();
    adapter = FakeHttpClientAdapter();
    tokenStorage = TokenStorage();
    final apiClient = ApiClient(baseUrl: 'https://test.invalid/', tokenStorage: tokenStorage, onSessionExpired: () async {});
    apiClient.dio.httpClientAdapter = adapter;
    repository = AuthRepository(apiClient: apiClient, tokenStorage: tokenStorage);
  });

  const userJson = {
    'id': 'user_123',
    'email': 'test@velar.dev',
    'is_active': true,
    'created_at': '2026-08-13T00:00:00Z',
  };

  FakeResponse tokenResponse({required String suffix}) => FakeResponse(
        statusCode: 200,
        body: {
          'access_token': 'access-$suffix',
          'refresh_token': 'refresh-$suffix',
          'token_type': 'bearer',
          'expires_in': 900,
        },
      );

  group('login', () {
    test('saves tokens and returns the user on success', () async {
      adapter.queue('POST', '/auth/login', tokenResponse(suffix: '1'));
      adapter.queue('GET', '/users/me', const FakeResponse(statusCode: 200, body: userJson));

      final user = await repository.login(email: 'test@velar.dev', password: 'TestPass123!');

      expect(user.id, 'user_123');
      expect(user.email, 'test@velar.dev');
      expect(await tokenStorage.readAccessToken(), 'access-1');
      expect(await tokenStorage.readRefreshToken(), 'refresh-1');
    });

    test('persists tokens even when the follow-up /users/me 404s', () async {
      adapter.queue('POST', '/auth/login', tokenResponse(suffix: '2'));
      adapter.queue(
        'GET',
        '/users/me',
        const FakeResponse(
          statusCode: 404,
          body: {
            'error': {'detail': 'Not Found', 'request_id': 'req-1'},
          },
        ),
      );

      await expectLater(
        repository.login(email: 'test@velar.dev', password: 'TestPass123!'),
        throwsA(isA<ApiHttpException>().having((e) => e.statusCode, 'statusCode', 404)),
      );

      expect(await tokenStorage.hasSession(), isTrue);
    });
  });

  group('register', () {
    test('creates the account, then a separate login signs it in', () async {
      adapter.queue('POST', '/auth/register', const FakeResponse(statusCode: 201, body: userJson));
      adapter.queue('POST', '/auth/login', tokenResponse(suffix: '3'));
      adapter.queue('GET', '/users/me', const FakeResponse(statusCode: 200, body: userJson));

      final registered = await repository.register(email: 'test@velar.dev', password: 'TestPass123!');
      final loggedIn = await repository.login(email: 'test@velar.dev', password: 'TestPass123!');

      expect(registered.email, 'test@velar.dev');
      expect(loggedIn.email, 'test@velar.dev');
      expect(await tokenStorage.hasSession(), isTrue);
    });
  });

  group('logout', () {
    test('clears the local session on a successful server call', () async {
      await tokenStorage.saveTokens(accessToken: 'a', refreshToken: 'r');
      adapter.queue('POST', '/auth/logout', const FakeResponse(statusCode: 204));

      await repository.logout();

      expect(await tokenStorage.hasSession(), isFalse);
    });

    test('still clears the local session when the server call fails', () async {
      await tokenStorage.saveTokens(accessToken: 'a', refreshToken: 'r');
      adapter.queue(
        'POST',
        '/auth/logout',
        const FakeResponse(
          statusCode: 500,
          body: {
            'error': {'detail': 'Internal Server Error', 'request_id': 'req-2'},
          },
        ),
      );

      await repository.logout();

      expect(await tokenStorage.hasSession(), isFalse);
    });

    test('does not call the server when there is no session to end', () async {
      await repository.logout();
      expect(adapter.requests, isEmpty);
    });
  });

  group('disabled accounts', () {
    test("a disabled account's login 403 stores no session", () async {
      FakeResponse forbidden(String detail) => FakeResponse(
            statusCode: 403,
            body: {
              'error': {'detail': detail, 'request_id': 'req_1'},
            },
          );
      adapter.queue('POST', '/auth/login', forbidden('Account is disabled'));

      Future<Object?> loginError() async {
        try {
          await repository.login(email: 'test@velar.dev', password: 'TestPass123!');
        } catch (e) {
          return e;
        }
        return null;
      }

      expect(await loginError(), isA<ApiException>());
      expect(await tokenStorage.hasSession(), isFalse);
    });
  });
}
