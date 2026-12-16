import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/settings_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/avatar_chip.dart';
import '../../../shared/widgets/screen_back_header.dart';
import '../../../shared/widgets/toggle_row.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_state.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider).valueOrNull;
    final themeMode = ref.watch(themeModeProvider);
    final user = authState is AuthAuthenticated ? authState.user : null;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 12, AppSpacing.gutter, 36),
          children: [
            ScreenBackHeader(title: 'You', titleStyle: AppTypography.title),
            const SizedBox(height: 20),
            Row(
              children: [
                AvatarChip(
                  initials: user?.initials ?? '?',
                  size: 60,
                  gradient: LinearGradient(colors: [AppColors.accent, AppColors.accentDim]),
                  foregroundColor: AppColors.accentInk,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (user?.fullName?.trim().isNotEmpty == true)
                        Text(user!.fullName!, style: AppTypography.titleSmall.copyWith(color: AppColors.text)),
                      Text(user?.email ?? '', style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.section),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Theme', style: AppTypography.label.copyWith(color: AppColors.text)),
                VelarSegmentedControl<ThemeMode>(
                  value: themeMode,
                  options: const [(ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark'), (ThemeMode.system, 'Auto')],
                  onChanged: (mode) => ref.read(themeModeProvider.notifier).set(mode),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.section),
            SecondaryPillButton(
              label: 'Sign out',
              foreground: AppColors.text,
              borderColor: AppColors.surface3,
              onPressed: () async {
                await ref.read(authControllerProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}
