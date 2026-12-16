import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

Duration motionDuration(BuildContext context, Duration duration) => reduceMotion(context) ? Duration.zero : duration;

extension MotionAware on Widget {
  Animate animateIn(BuildContext context, {Duration delay = Duration.zero, AnimateCallback? onPlay}) {
    final reduce = reduceMotion(context);
    return animate(
      delay: reduce ? Duration.zero : delay,
      autoPlay: !reduce,
      value: reduce ? 1 : null,
      onPlay: reduce ? null : onPlay,
    );
  }
}
