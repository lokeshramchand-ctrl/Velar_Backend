import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/motion.dart';

class NavTabSpec {
  const NavTabSpec({required this.label, required this.icon, required this.activeIcon});
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class BottomTabBar extends StatelessWidget {
  const BottomTabBar({super.key, required this.tabs, required this.currentIndex, required this.onTap});

  final List<NavTabSpec> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double _height = 64;
  static const double _inset = 6;

  @override
  Widget build(BuildContext context) {
    final slide = motionDuration(context, const Duration(milliseconds: 260));
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          height: _height,
          padding: const EdgeInsets.all(_inset),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.hairline),
            borderRadius: BorderRadius.circular(_height / 2),
            boxShadow: AppShadows.floatingNav,
          ),
          child: Stack(
            children: [
              AnimatedAlign(
                duration: slide,
                curve: Curves.easeOutCubic,
                alignment: Alignment(tabs.length == 1 ? 0 : -1 + 2 * currentIndex / (tabs.length - 1), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / tabs.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.accentTint,
                      borderRadius: BorderRadius.circular((_height - 2 * _inset) / 2),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(child: _Tab(spec: tabs[i], selected: i == currentIndex, onTap: () => onTap(i))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.spec, required this.selected, required this.onTap});
  final NavTabSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: spec.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? spec.activeIcon : spec.icon, size: 22, color: color),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                spec.label,
                maxLines: 1,
                style: AppTypography.captionStrong.copyWith(color: selected ? AppColors.text : AppColors.textMuted, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
