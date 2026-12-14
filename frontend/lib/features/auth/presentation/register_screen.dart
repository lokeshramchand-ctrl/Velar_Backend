import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/screen_back_header.dart';
import 'auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    await ref.read(authControllerProvider.notifier).register(email: email, password: password);
    final state = ref.read(authControllerProvider);
    if (!mounted) return;
    if (state.hasError) {
      final error = state.error;
      final message = error is ApiException ? error.message : 'Something went wrong. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                const ScreenBackHeader(),
                const SizedBox(height: 12),
                Text('Create your account', style: AppTypography.display.copyWith(color: AppColors.text)),
                const SizedBox(height: 10),
                Text(
                  'One account, every statement you add.',
                  style: AppTypography.body.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: 28),
                _label('Email'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _emailController,
                  style: AppTypography.body.copyWith(color: AppColors.text),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: _decoration('you@example.com'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return 'Enter your email';
                    if (!value.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                _label('Password'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _passwordController,
                  style: AppTypography.body.copyWith(color: AppColors.text),
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: _decoration('At least 8 characters').copyWith(
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Show password' : 'Hide password',
                      icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: AppColors.textFaint),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.length < 8) return 'Use at least 8 characters';
                    if (value.length > 128) return 'Password is too long';
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                _label('Confirm password'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _confirmController,
                  style: AppTypography.body.copyWith(color: AppColors.text),
                  obscureText: _obscure,
                  decoration: _decoration('Re-enter your password'),
                  onFieldSubmitted: (_) => _submit(),
                  validator: (value) {
                    if (value != _passwordController.text) return "Passwords don't match";
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                PrimaryPillButton(label: 'Create account', onPressed: _submit, loading: isLoading),
                const SizedBox(height: 20),
                Center(
                  child: TextButton(
                    onPressed: () => context.pop(),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 48)),
                    child: Text.rich(
                      TextSpan(
                        style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
                        children: [
                          const TextSpan(text: 'Already have an account?  '),
                          TextSpan(text: 'Sign in', style: AppTypography.buttonSmall.copyWith(color: AppColors.accentDim)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(text, style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted));

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      // Fill, borders and padding come from AppTheme's inputDecorationTheme.
    );
  }
}
