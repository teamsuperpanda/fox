import 'package:flutter/widgets.dart';

/// The app's motion tokens. Every duration and curve comes from here, so a
/// single change retimes the interface.
abstract final class Motion {
  static const Duration short = Duration(milliseconds: 120);
  static const Duration medium = Duration(milliseconds: 240);
  static const Duration long = Duration(milliseconds: 400);

  /// Things arriving on screen.
  static const Curve decelerate = Curves.easeOutCubic;

  /// Things leaving the screen.
  static const Curve accelerate = Curves.easeInCubic;

  /// [token], or [Duration.zero] when the platform asks for reduced motion.
  static Duration duration(BuildContext context, Duration token) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
          ? Duration.zero
          : token;
}
