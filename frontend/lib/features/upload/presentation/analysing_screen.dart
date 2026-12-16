import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../../../shared/widgets/pulsing_dot.dart';
import '../../statements/domain/job.dart';
import '../../statements/presentation/period_providers.dart';

class AnalysingScreen extends ConsumerStatefulWidget {
  const AnalysingScreen({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<AnalysingScreen> createState() => _AnalysingScreenState();
}

class _AnalysingScreenState extends ConsumerState<AnalysingScreen> {
  static const _stageLabels = [
    'Reading your statement',
    'Naming merchants',
    'Profiling behaviour',
    'Computing analytics',
    'Writing your signals',
  ];


  @override
  Widget build(BuildContext context) {
    final jobAsync = ref.watch(jobPollProvider(widget.jobId));

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1),
            radius: 1.2,
            colors: [AppColors.glow, AppColors.bg],
            stops: const [0, 0.62],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 14, AppSpacing.gutter, 30),
            child: jobAsync.when(
              loading: () => Center(child: CircularProgressIndicator(color: AppColors.accent)),
              error: (error, _) => _ErrorBody(
                message: error is ApiException ? error.message : 'Something went wrong while checking your statement.',
              ),
              data: (job) {
                if (job.status == JobStatus.failed) {
                  return _ErrorBody(message: job.errorMessage ?? "This statement couldn't be processed.");
                }
                if (job.status == JobStatus.completed) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    ref.read(selectedPeriodIdProvider.notifier).state = job.resourceId;
                    ref.invalidate(periodsProvider);
                    if (context.mounted) context.go('/shell/overview');
                  });
                }
                final progress = job.progressPercent.toDouble();
                final activeIndex = (progress / 100 * _stageLabels.length).floor().clamp(0, _stageLabels.length - 1);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Your statement', style: AppTypography.label.copyWith(color: AppColors.text)),
                        Text('Running in background', style: AppTypography.captionStrong.copyWith(color: AppColors.textMuted)),
                      ],
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 28),
                            Center(
                              child: ProgressRing(
                                percent: progress,
                                centerLabel: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(text: '${progress.round()}', style: AppTypography.amountLarge.copyWith(color: AppColors.text)),
                                      TextSpan(text: '%', style: AppTypography.amountMedium.copyWith(color: AppColors.text)),
                                    ],
                                  ),
                                ),
                                centerSubLabel: job.stage?.toUpperCase(),
                              ),
                            ),
                            const SizedBox(height: 28),
                            Text('Finding your patterns', textAlign: TextAlign.center, style: AppTypography.titleSmall.copyWith(color: AppColors.text)),
                            const SizedBox(height: 10),
                            Text(
                              'Profiling merchant behaviour - how often you pay them, and how much is normal.',
                              textAlign: TextAlign.center,
                              style: AppTypography.body.copyWith(color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 26),
                            for (var i = 0; i < _stageLabels.length; i++) _StageRow(label: _stageLabels[i], state: i < activeIndex ? _StageState.done : i == activeIndex ? _StageState.active : _StageState.pending),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.hairline), borderRadius: BorderRadius.circular(14)),
                      child: Text(
                        "We'll show your top merchant and biggest signal the moment this finishes.",
                        style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

enum _StageState { done, active, pending }

class _StageRow extends StatelessWidget {
  const _StageRow({required this.label, required this.state});
  final String label;
  final _StageState state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Opacity(
        opacity: state == _StageState.pending ? 0.4 : 1,
        child: Row(
          children: [
            if (state == _StageState.done)
              Icon(Icons.check_circle_rounded, color: AppColors.accent, size: 18)
            else if (state == _StageState.active)
              SizedBox(
                width: 18,
                height: 18,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.accent, width: 2))),
                    PulsingDot(color: AppColors.accent, size: 7),
                  ],
                ),
              )
            else
              Container(width: 18, height: 18, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.textFaint))),
            const SizedBox(width: 12),
            Text(
              label,
              style: (state == _StageState.active ? AppTypography.label : AppTypography.caption).copyWith(color: AppColors.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, color: AppColors.rose, size: 40),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: 20),
          PrimaryPillButton(label: 'Back to overview', expand: false, onPressed: () => context.go('/shell/overview')),
        ],
      ),
    );
  }
}
