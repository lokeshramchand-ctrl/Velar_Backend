import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../../shared/widgets/bottom_tab_bar.dart';

/// Hosts the 3-tab shell (Overview/Signals/Activity) above the docked
/// [BottomTabBar].
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _tabs = [
    NavTabSpec(label: 'Overview', icon: Icons.space_dashboard_outlined, activeIcon: Icons.space_dashboard_rounded),
    NavTabSpec(label: 'Signals', icon: Icons.bolt_outlined, activeIcon: Icons.bolt_rounded),
    NavTabSpec(label: 'Activity', icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      // The bar floats over the content; extendBody hands its height to the
      // tabs as MediaQuery.padding.bottom so their scroll padding clears it.
      extendBody: true,
      body: widget.navigationShell,
      bottomNavigationBar: BottomTabBar(
        tabs: _tabs,
        currentIndex: widget.navigationShell.currentIndex,
        onTap: (index) => widget.navigationShell.goBranch(index, initialLocation: index == widget.navigationShell.currentIndex),
      ),
    );
  }
}
