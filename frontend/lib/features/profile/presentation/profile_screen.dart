import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/notifications/local_notifications_service.dart';
import '../../../core/providers/feature_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../shared/widgets/screen_back_header.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/toggle_row.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_state.dart';
import '../../developer/presentation/developer_settings.dart';
import '../../statements/domain/statement.dart';
import '../../statements/domain/transaction.dart';
import '../../statements/presentation/period_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider).valueOrNull;
    final periodsAsync = ref.watch(periodsProvider);
    final themeMode = ref.watch(themeModeProvider);

    final user = authState is AuthAuthenticated ? authState.user : null;
    final initials = user?.initials ?? '?';

    final periods = periodsAsync.valueOrNull ?? const <Statement>[];
    final completed = periods.where((p) => p.processingStatus == ProcessingStatus.completed).toList();
    final totalTxns = completed.fold<int>(0, (sum, p) => sum + p.transactionCount);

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
                UserAvatar(seed: user?.id, initials: initials, size: 60, gradient: LinearGradient(colors: [AppColors.accent, AppColors.accentDim]), foregroundColor: AppColors.accentInk),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // With no name set, the email is the title - don't
                      // repeat it underneath as well.
                      if (user?.fullName?.trim().isNotEmpty == true) ...[
                        Text(user!.fullName!, style: AppTypography.titleSmall.copyWith(color: AppColors.text)),
                        const SizedBox(height: 2),
                        Text(user.email, style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted)),
                      ] else
                        Text(user?.email ?? '', style: AppTypography.label.copyWith(color: AppColors.text)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit name',
                  onPressed: () => _editName(context, ref, user?.fullName),
                  style: IconButton.styleFrom(backgroundColor: AppColors.surface2, fixedSize: const Size(44, 44)),
                  icon: Icon(Icons.edit_outlined, size: 20, color: AppColors.text),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // One sentence rather than three equal stat tiles.
            Text.rich(
              TextSpan(
                style: AppTypography.body.copyWith(color: AppColors.textMuted),
                children: [
                  _stat('${periods.length}'),
                  TextSpan(text: periods.length == 1 ? ' period  ·  ' : ' periods  ·  '),
                  _stat('$totalTxns'),
                  const TextSpan(text: ' transactions analysed'),
                  if (completed.length != periods.length) ...[
                    const TextSpan(text: '  ·  '),
                    _stat('${periods.length - completed.length}'),
                    const TextSpan(text: ' in progress'),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            const _SectionLabel('Data'),
            const SizedBox(height: 10),
            _Card(
              children: [
                _NavRow(icon: Icons.calendar_month_outlined, title: 'Manage periods', trailing: '${periods.length}', onTap: () => context.push('/profile/periods')),
                Divider(height: 1, color: AppColors.hairline),
                Divider(height: 1, color: AppColors.hairline),
                Consumer(builder: (context, ref, _) {
                  final keep = ref.watch(keepOriginalPdfsProvider);
                  return ToggleRow(title: 'Keep original PDFs', value: keep, onChanged: (v) => ref.read(keepOriginalPdfsProvider.notifier).set(v));
                }),
                Divider(height: 1, color: AppColors.hairline),
                _NavRow(icon: Icons.ios_share_rounded, title: 'Export my data', onTap: () => _exportData(context, ref)),
              ],
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Appearance & alerts'),
            const SizedBox(height: 10),
            _Card(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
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
                ),
                Divider(height: 1, color: AppColors.hairline),
                Consumer(builder: (context, ref, _) {
                  final value = ref.watch(notifyAnalysisFinishedProvider);
                  return ToggleRow(
                    title: 'Analysis finished',
                    subtitle: 'Push when a period is ready',
                    value: value,
                    onChanged: (v) => _setNotificationPreference(ref.read(notifyAnalysisFinishedProvider.notifier), v),
                  );
                }),
                Divider(height: 1, color: AppColors.hairline),
                Consumer(builder: (context, ref, _) {
                  final value = ref.watch(notifyUnusualSpendProvider);
                  return ToggleRow(
                    title: 'Unusual spend',
                    subtitle: 'Only signals marked Watch',
                    value: value,
                    onChanged: (v) => _setNotificationPreference(ref.read(notifyUnusualSpendProvider.notifier), v),
                  );
                }),
              ],
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Developer'),
            const SizedBox(height: 10),
            _Card(
              children: [
                // Same gesture and same sheet as the login screen's footer -
                // whichever one you find first, the other stays in sync.
                DeveloperUnlockGesture(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Row(
                      children: [
                        Icon(Icons.code_rounded, size: 22, color: AppColors.textMuted),
                        const SizedBox(width: 14),
                        Expanded(child: Text('Developer settings', style: AppTypography.label.copyWith(color: AppColors.text))),
                        Consumer(builder: (context, ref, _) {
                          final unlocked = ref.watch(developerModeUnlockedProvider);
                          return unlocked ? Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.textFaint) : const SizedBox.shrink();
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Legal'),
            const SizedBox(height: 10),
            _Card(
              children: [
                _NavRow(icon: Icons.privacy_tip_outlined, title: 'Privacy Policy', onTap: () => context.push('/profile/privacy')),
                Divider(height: 1, color: AppColors.hairline),
                _NavRow(icon: Icons.description_outlined, title: 'Terms of Service', onTap: () => context.push('/profile/terms')),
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
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: () => _confirmDeleteAccount(context, ref),
                child: Text('Delete account and all data', style: AppTypography.buttonSmall.copyWith(color: AppColors.rose)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Switching an alert on is the moment to ask for notification permission -
  /// asking only when the alert would fire means it silently never shows.
  Future<void> _setNotificationPreference(BoolPreferenceController preference, bool enabled) async {
    preference.set(enabled);
    if (enabled) await LocalNotificationsService.instance.requestPermission();
  }

  Future<void> _editName(BuildContext context, WidgetRef ref, String? currentName) async {
    final controller = TextEditingController(text: currentName ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Edit name', style: AppTypography.label.copyWith(color: AppColors.text)),
        content: TextField(controller: controller, style: TextStyle(color: AppColors.text), decoration: const InputDecoration(hintText: 'Your name')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Cancel', style: TextStyle(color: AppColors.textMuted))),
          TextButton(onPressed: () => Navigator.of(context).pop(controller.text.trim()), child: Text('Save', style: TextStyle(color: AppColors.accent))),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(authRepositoryProvider).updateProfile(fullName: result.isEmpty ? null : result);
      await ref.read(authControllerProvider.notifier).refreshUser();
      messenger.showSnackBar(SnackBar(content: const Text('Name updated'), backgroundColor: AppColors.surface3));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message), backgroundColor: AppColors.rose));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: const Text("Couldn't update your name. Please try again."), backgroundColor: AppColors.rose));
    }
  }

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    final period = ref.read(currentPeriodProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (period == null) {
      messenger.showSnackBar(SnackBar(content: const Text('Add a statement first to export its transactions.'), backgroundColor: AppColors.surface3));
      return;
    }
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(child: CircularProgressIndicator(color: AppColors.accent)),
    );
    try {
      final repo = ref.read(statementsRepositoryProvider);
      final transactions = <Transaction>[];
      var page = 1;
      // Safety cap, not a truncation limit: 500 pages * 100/page = 50k
      // transactions, far beyond any real statement - guards against an
      // infinite loop if the backend ever reports a bad total_pages.
      const maxPages = 500;
      while (page <= maxPages) {
        final result = await repo.transactions(period.id, page: page, pageSize: 100, sortBy: 'timestamp', sortOrder: 'desc');
        transactions.addAll(result.items);
        if (page >= result.totalPages) break;
        page++;
      }
      final buffer = StringBuffer('date,merchant,category,amount,type,status\n');
      for (final txn in transactions) {
        buffer.writeln('${txn.timestamp.toIso8601String()},${txn.merchant ?? ''},${txn.category ?? ''},${txn.amount},${txn.transactionType.name},${txn.status.name}');
      }
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      await Share.share(buffer.toString(), subject: 'Velar export - ${period.originalFilename}');
    } on ApiException catch (e) {
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      messenger.showSnackBar(SnackBar(content: Text(e.message), backgroundColor: AppColors.rose));
    }
  }


  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete account?', style: AppTypography.label.copyWith(color: AppColors.text)),
        content: Text(
          "This signs you out and clears this device's local session. Full account and data deletion isn't available from the app yet - contact support to permanently delete your account.",
          style: AppTypography.caption.copyWith(color: AppColors.textMuted),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text('Cancel', style: TextStyle(color: AppColors.textMuted))),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text('Sign out', style: TextStyle(color: AppColors.rose))),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(authControllerProvider.notifier).logout();
    if (context.mounted) context.go('/login');
  }
}

TextSpan _stat(String value) => TextSpan(text: value, style: AppTypography.amount.copyWith(color: AppColors.text));

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Semantics(header: true, child: Text(text, style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted))),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.hairline), borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(children: children),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.title, this.trailing, required this.onTap});
  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.textMuted),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: AppTypography.label.copyWith(color: AppColors.text))),
            if (trailing != null) Text(trailing!, style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted)),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.textFaint),
          ],
        ),
      ),
    );
  }
}
