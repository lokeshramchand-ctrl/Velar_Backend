import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../storage/token_storage.dart';
import '../config/api_environment.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final sessionExpiredTickProvider = StateProvider<int>((ref) => 0);

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return ApiClient(
    baseUrl: apiBaseUrl,
    tokenStorage: tokenStorage,
    onSessionExpired: () async {
      ref.read(sessionExpiredTickProvider.notifier).state++;
    },
  );
});
