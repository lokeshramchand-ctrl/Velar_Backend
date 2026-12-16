import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_buttons.dart';
import 'auth_controller.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final unreachable = !auth.isLoading && auth.hasError && !auth.hasValue;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Velar', style: AppTypography.wordmark.copyWith(color: AppColors.text)),
            const SizedBox(height: 28),
            if (unreachable) ...[
              Text("Couldn't reach Velar.", style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
              const SizedBox(height: 16),
              PrimaryPillButton(
                label: 'Try again',
                expand: false,
                onPressed: () => ref.invalidate(authControllerProvider),
              ),
              const SizedBox(height: 10),
              SecondaryPillButton(
                label: 'Sign out',
                expand: false,
                foreground: AppColors.textMuted,
                borderColor: AppColors.hairline,
                onPressed: () => ref.read(authControllerProvider.notifier).logout(),
              ),
            ] else
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent),
              ),
          ],
        ),
      ),
    );
  }
}
