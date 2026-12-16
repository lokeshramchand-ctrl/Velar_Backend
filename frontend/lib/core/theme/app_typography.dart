import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

TextStyle _t(TextStyle style) => style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

TextStyle _display(double size, FontWeight weight, {double? height, double tracking = 0}) =>
    _t(GoogleFonts.spaceGrotesk(fontSize: size, fontWeight: weight, height: height, letterSpacing: tracking * size));

TextStyle _text(double size, FontWeight weight, {double? height, double tracking = 0}) =>
    _t(GoogleFonts.manrope(fontSize: size, fontWeight: weight, height: height, letterSpacing: tracking * size));

abstract final class AppTypography {
  static final TextStyle amountHero = _display(46, FontWeight.w700, height: 1, tracking: -0.035);
  static final TextStyle amountLarge = _display(36, FontWeight.w700, height: 1.05, tracking: -0.025);
  static final TextStyle amountMedium = _display(21, FontWeight.w700, height: 1.15, tracking: -0.01);
  static final TextStyle amount = _display(18, FontWeight.w600, height: 1.2);
  static final TextStyle amountSmall = _display(16, FontWeight.w600, height: 1.25);

  static final TextStyle display = _display(32, FontWeight.w700, height: 1.15, tracking: -0.03);
  static final TextStyle title = _display(28, FontWeight.w700, height: 1.15, tracking: -0.025);
  static final TextStyle titleSmall = _display(22, FontWeight.w700, height: 1.25, tracking: -0.015);
  static final TextStyle headline = _display(18, FontWeight.w600, height: 1.3, tracking: -0.005);
  static final TextStyle wordmark = _display(17, FontWeight.w700, tracking: -0.01);

  static final TextStyle bodyLarge = _text(17, FontWeight.w600, height: 1.45, tracking: -0.005);
  static final TextStyle body = _text(16, FontWeight.w500, height: 1.5);
  static final TextStyle bodySmall = _text(14, FontWeight.w500, height: 1.45);
  static final TextStyle label = _text(16, FontWeight.w600, height: 1.3);
  static final TextStyle button = _text(16, FontWeight.w700, height: 1.2);
  static final TextStyle buttonSmall = _text(14, FontWeight.w700, height: 1.2);
  static final TextStyle caption = _text(13, FontWeight.w500, height: 1.4);
  static final TextStyle captionStrong = _text(13, FontWeight.w700, height: 1.4);
  static final TextStyle overline = _text(12, FontWeight.w700, height: 1.3, tracking: 0.04);
  static final TextStyle badge = _text(11, FontWeight.w700, height: 1.2, tracking: 0.03);
}
