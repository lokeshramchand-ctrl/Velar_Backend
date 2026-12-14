import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../developer/presentation/developer_settings.dart';
import '../../statements/presentation/period_providers.dart';
import 'auth_controller.dart';
import 'auth_state.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(text: kDebugMode && AppConfig.devEmail.isNotEmpty ? AppConfig.devEmail : null);
  late final _passwordController = TextEditingController(text: kDebugMode && AppConfig.devPassword.isNotEmpty ? AppConfig.devPassword : null);
  bool _obscure = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    await ref.read(authControllerProvider.notifier).login(email: email, password: password);
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      final error = state.error;
      final message = error is ApiException ? error.message : 'Something went wrong. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    // Signed in but still on this screen means the router is waiting for the
    // user's periods to pick Overview vs onboarding - keep the button busy
    // through that too, or the form looks idle after a successful sign-in.
    final loadingPeriods = authState.valueOrNull is AuthAuthenticated && ref.watch(periodsProvider).isLoading;
    final isLoading = authState.isLoading || loadingPeriods;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 56, AppSpacing.gutter, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome back', style: AppTypography.display.copyWith(color: AppColors.text)),
                const SizedBox(height: 10),
                Text(
                  'Sign in to see your spending, explained.',
                  style: AppTypography.body.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: 36),
                const _FieldLabel('Email'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _emailController,
                  style: AppTypography.body.copyWith(color: AppColors.text),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: _fieldDecoration('you@example.com'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return 'Enter your email';
                    if (!value.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                const _FieldLabel('Password'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _passwordController,
                  style: AppTypography.body.copyWith(color: AppColors.text),
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.password],
                  decoration: _fieldDecoration('••••••••').copyWith(
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Show password' : 'Hide password',
                      icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: AppColors.textFaint),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  onFieldSubmitted: (_) => _submit(),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Enter your password';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                PrimaryPillButton(label: 'Sign in', onPressed: _submit, loading: isLoading),
                const SizedBox(height: 20),
                Center(
                  child: TextButton(
                    onPressed: () => context.push('/register'),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 48)),
                    child: Text.rich(
                      TextSpan(
                        style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
                        children: [
                          const TextSpan(text: 'New to Velar?  '),
                          TextSpan(text: 'Create an account', style: AppTypography.buttonSmall.copyWith(color: AppColors.accentDim)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                // The only entry point to Developer settings that works when
                // the backend is down - Profile is behind a successful sign-in,
                // which is exactly what an unreachable backend prevents.
                const Center(child: DeveloperUnlockGesture(child: _BuildStamp())),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      // Fill, borders and padding come from AppTheme's inputDecorationTheme.
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted));
  }
}

/// The version line at the foot of the login screen, and the thing you tap
/// five times to reveal Developer settings - the same affordance Android
/// uses for its own Developer options.
///
/// Deliberately shows the version rather than the wordmark: test/widget_test.dart
/// asserts that exactly one widget renders the text "Velar" on first frame,
/// and a wordmark here would satisfy that finder from the login screen and
/// mask what it is actually checking.
class _BuildStamp extends StatelessWidget {
  const _BuildStamp();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final info = snapshot.data;
        final label = info == null ? 'Version' : 'Version ${info.version} (${info.buildNumber})';
        return Text(label, style: AppTypography.caption.copyWith(color: AppColors.textFaint));
      },
    );
  }
}
