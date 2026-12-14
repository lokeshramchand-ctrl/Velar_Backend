import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/activity/presentation/activity_screen.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/auth_state.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/legal/presentation/privacy_policy_screen.dart';
import '../../features/legal/presentation/terms_of_service_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/overview/presentation/category_drilldown_screen.dart';
import '../../features/overview/presentation/overview_screen.dart';
import '../../features/profile/presentation/manage_periods_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/signals/presentation/recurring_screen.dart';
import '../../features/signals/presentation/signals_screen.dart';
import '../../features/statements/domain/statement.dart';
import '../../features/statements/presentation/period_providers.dart';
import '../../features/upload/presentation/analysing_screen.dart';
import '../../features/upload/presentation/rejected_screen.dart';
import 'app_shell.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
    ref.listen(periodsProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    // Starts on the splash, not /login: a signed-in user must never see the
    // login form flash up while their stored session is being checked.
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final onSplash = loc == '/splash';
      final onAuthPages = const {'/login', '/register'}.contains(loc);

      final authAsync = ref.read(authControllerProvider);
      if (authAsync.isLoading && !authAsync.hasValue) {
        // Cold start: hold on the splash. A sign-in from the login form also
        // passes through here, and must stay on the form (its button spins).
        return onSplash || onAuthPages ? null : '/splash';
      }

      // The stored session couldn't be checked (offline / server trouble): stay on
      // the splash, which offers a retry, instead of dropping a signed-in user at login.
      // A failed sign-in also lands here (AsyncValue.guard) and must stay on its form.
      if (authAsync.hasError && !authAsync.hasValue) return onSplash || onAuthPages ? null : '/splash';

      final authState = authAsync.valueOrNull;
      if (authState == null || authState is AuthUnauthenticated) {
        return onAuthPages ? null : '/login';
      }

      // Authenticated from here on. periodsProvider is keyed on the signed-in
      // user, so it reloads on every sign-in - wait for that fresh result
      // (not a previous user's, or the signed-out empty list) before deciding
      // between onboarding and overview.
      final periodsAsync = ref.read(periodsProvider);
      if (periodsAsync.isLoading && (onSplash || onAuthPages || !periodsAsync.hasValue)) {
        return null;
      }
      // A failed load is not "no periods": send them to Overview, whose own
      // error state offers a retry, rather than into first-run onboarding.
      if (periodsAsync.hasError && !periodsAsync.hasValue) {
        return onSplash || onAuthPages ? '/shell/overview' : null;
      }
      final periods = periodsAsync.valueOrNull ?? const <Statement>[];
      final hasPeriods = periods.isNotEmpty;

      if (onSplash || onAuthPages) {
        return hasPeriods ? '/shell/overview' : '/onboarding';
      }
      // Only a *finished* period pulls someone off onboarding. A first upload
      // makes the list non-empty the moment it is accepted, and redirecting
      // then would tear down the upload sheet before it opens the Analysing
      // screen - which takes them to Overview itself once the job completes.
      if (loc == '/onboarding' && periods.any((p) => p.processingStatus == ProcessingStatus.completed)) {
        return '/shell/overview';
      }
      if (loc.startsWith('/shell') && !hasPeriods) return '/onboarding';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingScreen()),
      GoRoute(
        path: '/upload/analysing/:jobId',
        builder: (context, state) => AnalysingScreen(jobId: state.pathParameters['jobId']!),
      ),
      GoRoute(
        path: '/upload/rejected',
        builder: (context, state) => RejectedScreen(message: state.extra as String?),
      ),
      GoRoute(
        path: '/category/:category',
        builder: (context, state) => CategoryDrilldownScreen(category: Uri.decodeComponent(state.pathParameters['category']!)),
      ),
      GoRoute(path: '/recurring', builder: (context, state) => const RecurringScreen()),
      GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
      GoRoute(path: '/profile/periods', builder: (context, state) => const ManagePeriodsScreen()),
      GoRoute(path: '/profile/privacy', builder: (context, state) => const PrivacyPolicyScreen()),
      GoRoute(path: '/profile/terms', builder: (context, state) => const TermsOfServiceScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/shell/overview', builder: (context, state) => const OverviewScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/shell/signals', builder: (context, state) => const SignalsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/shell/activity', builder: (context, state) => const ActivityScreen())]),
        ],
      ),
    ],
  );
});
