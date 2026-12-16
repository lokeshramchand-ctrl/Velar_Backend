import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../data/auth_repository.dart';
import 'auth_state.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    apiClient: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(AuthController.new);

final signedInUserIdProvider = Provider<String?>((ref) {
  final state = ref.watch(authControllerProvider).valueOrNull;
  return state is AuthAuthenticated ? state.user.id : null;
});

class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    ref.listen(sessionExpiredTickProvider, (previous, next) {
      if (previous != null && next != previous) {
        state = const AsyncData(AuthState.unauthenticated());
      }
    });

    final repo = ref.watch(authRepositoryProvider);
    if (!await repo.hasSession()) {
      return const AuthState.unauthenticated();
    }
    try {
      final user = await repo.fetchCurrentUser();
      return AuthState.authenticated(user);
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) return const AuthState.unauthenticated();
      rethrow;
    } catch (_) {
      return const AuthState.unauthenticated();
    }
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final user = await ref.read(authRepositoryProvider).login(email: email, password: password);
      return AuthState.authenticated(user);
    });
  }

  Future<void> register({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.register(email: email, password: password);
      return AuthState.authenticated(await repo.login(email: email, password: password));
    });
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(AuthState.unauthenticated());
  }

  Future<void> refreshUser() async {
    final current = state.valueOrNull;
    if (current is! AuthAuthenticated) return;
    try {
      final user = await ref.read(authRepositoryProvider).fetchCurrentUser();
      state = AsyncData(AuthState.authenticated(user));
    } catch (_) {
    }
  }
}
