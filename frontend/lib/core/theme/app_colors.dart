import 'dart:ui';

import 'oklch.dart';

class _Palette {
  _Palette.light()
      : bg = oklch(0.975, 0.004, 250),
        surface = oklch(1.0, 0, 0),
        surface2 = oklch(0.955, 0.006, 250),
        surface3 = oklch(0.915, 0.008, 250),
        hairline = oklch(0.905, 0.007, 250),
        text = oklch(0.22, 0.016, 250),
        textMuted = oklch(0.45, 0.016, 250),
        textFaint = oklch(0.53, 0.014, 250),
        accent = oklch(0.50, 0.12, 158),
        accentDim = oklch(0.47, 0.10, 158),
        accentInk = oklch(0.99, 0.01, 158),
        accentTint = oklch(0.95, 0.04, 158),
        violet = oklch(0.52, 0.15, 292),
        sky = oklch(0.52, 0.12, 240),
        amber = oklch(0.55, 0.12, 62),
        rose = oklch(0.53, 0.17, 22),
        amberTint = oklch(0.955, 0.04, 80),
        roseTint = oklch(0.955, 0.03, 18),
        violetTint = oklch(0.955, 0.025, 292),
        skyTint = oklch(0.955, 0.025, 238),
        amberInk = oklch(0.42, 0.10, 62),
        violetInk = oklch(0.40, 0.12, 292),
        skyInk = oklch(0.40, 0.10, 238),
        roseInk = oklch(0.42, 0.14, 20),
        skeletonBase = oklch(0.935, 0.006, 250),
        skeletonHighlight = oklch(0.965, 0.004, 250),
        glow = oklch(0.92, 0.05, 158),
        scrimHeavy = oklch(0.20, 0.02, 250, 0.55),
        scrimMedium = oklch(0.20, 0.02, 250, 0.30),
        shadow = oklch(0.30, 0.03, 250, 1);

  _Palette.dark()
      : bg = oklch(0.165, 0.010, 250),
        surface = oklch(0.205, 0.012, 250),
        surface2 = oklch(0.24, 0.013, 250),
        surface3 = oklch(0.295, 0.014, 250),
        hairline = oklch(1.0, 0, 0, 0.10),
        text = oklch(0.96, 0.005, 250),
        textMuted = oklch(0.78, 0.012, 250),
        textFaint = oklch(0.66, 0.014, 250),
        accent = oklch(0.82, 0.13, 158),
        accentDim = oklch(0.76, 0.12, 156),
        accentInk = oklch(0.24, 0.06, 158),
        accentTint = oklch(0.30, 0.05, 158),
        violet = oklch(0.75, 0.12, 292),
        sky = oklch(0.77, 0.10, 238),
        amber = oklch(0.82, 0.12, 78),
        rose = oklch(0.73, 0.14, 20),
        amberTint = oklch(0.30, 0.05, 75),
        roseTint = oklch(0.30, 0.05, 18),
        violetTint = oklch(0.30, 0.05, 292),
        skyTint = oklch(0.30, 0.04, 238),
        amberInk = oklch(0.88, 0.09, 80),
        violetInk = oklch(0.86, 0.08, 292),
        skyInk = oklch(0.88, 0.06, 238),
        roseInk = oklch(0.86, 0.08, 18),
        skeletonBase = oklch(0.24, 0.013, 250),
        skeletonHighlight = oklch(0.30, 0.014, 250),
        glow = oklch(0.27, 0.05, 158),
        scrimHeavy = oklch(0.08, 0.01, 250, 0.75),
        scrimMedium = oklch(0.08, 0.01, 250, 0.45),
        shadow = oklch(0, 0, 0, 1);

  final Color bg, surface, surface2, surface3, hairline;
  final Color text, textMuted, textFaint;
  final Color accent, accentDim, accentInk, accentTint;
  final Color violet, sky, amber, rose;
  final Color amberTint, roseTint, violetTint, skyTint;
  final Color amberInk, violetInk, skyInk, roseInk;
  final Color skeletonBase, skeletonHighlight, glow, scrimHeavy, scrimMedium, shadow;
}

abstract final class AppColors {
  static final _light = _Palette.light();
  static final _dark = _Palette.dark();
  static _Palette _p = _light;

  static void useBrightness(Brightness brightness) => _p = brightness == Brightness.dark ? _dark : _light;
  static bool get isDark => identical(_p, _dark);

  static Color get bg => _p.bg;
  static Color get surface => _p.surface;
  static Color get surface2 => _p.surface2;
  static Color get surface3 => _p.surface3;
  static Color get hairline => _p.hairline;
  static Color get text => _p.text;
  static Color get textMuted => _p.textMuted;
  static Color get textFaint => _p.textFaint;

  static Color get accent => _p.accent;
  static Color get accentDim => _p.accentDim;
  static Color get accentInk => _p.accentInk;
  static Color get accentTint => _p.accentTint;

  static Color get violet => _p.violet;
  static Color get sky => _p.sky;
  static Color get amber => _p.amber;
  static Color get rose => _p.rose;
  static Color get amberTint => _p.amberTint;
  static Color get roseTint => _p.roseTint;
  static Color get violetTint => _p.violetTint;
  static Color get skyTint => _p.skyTint;
  static Color get amberInk => _p.amberInk;
  static Color get violetInk => _p.violetInk;
  static Color get skyInk => _p.skyInk;
  static Color get roseInk => _p.roseInk;

  static Color get skeletonBase => _p.skeletonBase;
  static Color get skeletonHighlight => _p.skeletonHighlight;
  static Color get glow => _p.glow;
  static Color get scrimHeavy => _p.scrimHeavy;
  static Color get scrimMedium => _p.scrimMedium;
  static Color get shadow => _p.shadow;

  static Color forCategory(String category) {
    switch (category.toLowerCase()) {
      case 'food':
      case 'friends':
        return accentDim;
      case 'travel':
      case 'personal care':
      case 'education':
        return violet;
      case 'bills':
      case 'healthcare':
      case 'utility':
        return amber;
      case 'shopping':
      case 'entertainment':
      case 'subscription':
        return sky;
      case 'income':
        return accent;
      default:
        return rose;
    }
  }

}
