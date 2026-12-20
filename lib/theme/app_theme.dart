import 'package:flutter/cupertino.dart' show CupertinoRouteTransitionMixin;
import 'package:flutter/material.dart';
import 'package:fox/theme/design_tokens.dart';
import 'package:fox/theme/fade_through_page_transitions.dart';
import 'package:fox/theme/motion.dart';

class AppTheme {
  static const _fontFamily = 'Inter';

  /// iOS and macOS keep the Cupertino transition, which is the only builder
  /// that installs the interactive edge-swipe back gesture. Every other
  /// platform gets the fade-through transition.
  ///
  /// [reduceMotion] pins both durations to zero, because the builders'
  /// duration getters have no context to read the platform setting.
  static PageTransitionsTheme pageTransitions({bool reduceMotion = false}) {
    final fade = FadeThroughPageTransitionsBuilder(
      duration: reduceMotion ? Duration.zero : Motion.long,
    );
    final cupertino = ReducedMotionCupertinoPageTransitionsBuilder(
      duration: reduceMotion
          ? Duration.zero
          : CupertinoRouteTransitionMixin.kTransitionDuration,
    );
    return PageTransitionsTheme(
      builders: {
        TargetPlatform.android: fade,
        TargetPlatform.iOS: cupertino,
        TargetPlatform.macOS: cupertino,
        TargetPlatform.windows: fade,
        TargetPlatform.linux: fade,
        TargetPlatform.fuchsia: fade,
      },
    );
  }

  /// MaterialApp.builder wrapper: rebuilds the page transitions with the
  /// platform's reduced motion setting, which is only readable below
  /// MaterialApp.
  static Widget applyReducedMotion(BuildContext context, Widget? child) {
    final reduceMotion = MediaQuery.maybeReduceMotionOf(context) ?? false;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Theme(
      data: Theme.of(context).copyWith(
        pageTransitionsTheme: pageTransitions(
          reduceMotion: reduceMotion || disableAnimations,
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }

  static ThemeData light(Color accent) {
    final bg = Color.lerp(const Color(0xFFF8F5F1), accent, 0.06)!;
    return _build(
      brightness: Brightness.light,
      accent: accent,
      bg: bg,
      fg: const Color(0xFF333333),
      secondary: const Color(0xFFC7B8A5),
    );
  }

  static ThemeData dark(Color accent) {
    final bg = Color.lerp(const Color(0xFF202124), accent, 0.04)!;
    return _build(
      brightness: Brightness.dark,
      accent: accent,
      bg: bg,
      fg: const Color(0xFFF8F5F1),
      secondary: const Color(0xFFE8D5C2),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color accent,
    required Color bg,
    required Color fg,
    required Color secondary,
  }) {
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      fontFamily: _fontFamily,
      pageTransitionsTheme: pageTransitions(),
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: _fontFamily,
          color: fg,
          fontSize: DesignTokens.titleSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: bg,
      ),
      snackBarTheme: _snackBarTheme,
      textTheme: ThemeData(brightness: brightness).textTheme,
      colorScheme: _colorScheme(brightness, accent, secondary),
    );
  }

  static const SnackBarThemeData _snackBarTheme = SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    elevation: DesignTokens.elevationRaised,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(DesignTokens.radiusMd)),
    ),
    insetPadding: EdgeInsets.fromLTRB(
      DesignTokens.spaceLg,
      DesignTokens.spaceSm,
      DesignTokens.spaceLg,
      DesignTokens.spaceLg,
    ),
  );

  /// WCAG AA friendly error colours. The Material defaults derived from a
  /// light seed can drop below 4.5:1 on our tinted backgrounds, so error and
  /// onError are pinned to a pair that passes in both themes.
  static ColorScheme _colorScheme(
    Brightness brightness,
    Color accent,
    Color secondary,
  ) {
    final base = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final isLight = brightness == Brightness.light;
    return base.copyWith(
      secondary: secondary,
      error: isLight ? const Color(0xFFB3261E) : const Color(0xFFF2B8B5),
      onError: isLight ? Colors.white : const Color(0xFF601410),
    );
  }
}
