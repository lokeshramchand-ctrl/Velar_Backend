import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:velar/core/providers/settings_providers.dart';
import 'package:velar/features/auth/presentation/auth_controller.dart';
import 'package:velar/features/auth/presentation/auth_state.dart';
import 'package:velar/features/statements/domain/statement.dart';
import 'package:velar/features/statements/presentation/period_providers.dart';
import 'package:velar/main.dart';

class _FakeAuthController extends AuthController {
  @override
  Future<AuthState> build() async => const AuthState.unauthenticated();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('VelarApp boots to the splash screen', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authControllerProvider.overrideWith(_FakeAuthController.new),
          periodsProvider.overrideWith((ref) async => const <Statement>[]),
        ],
        child: const VelarApp(),
      ),
    );

    expect(find.text('Velar'), findsOneWidget);
  });
}
