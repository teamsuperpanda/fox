import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/theme/app_theme.dart';
import 'package:fox/theme/fade_through_page_transitions.dart';
import 'package:fox/theme/motion.dart';

const _accent = Color(0xFF8B9A6B);

Duration? _pushedDuration;

Widget _app({TargetPlatform? platform}) {
  var theme = AppTheme.light(_accent);
  if (platform != null) theme = theme.copyWith(platform: platform);
  return MaterialApp(
    theme: theme,
    builder: AppTheme.applyReducedMotion,
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => Builder(
              builder: (context) {
                _pushedDuration = ModalRoute.of(context)!.transitionDuration;
                return const Text('pushed');
              },
            ),
          ),
        ),
        child: const Text('push'),
      ),
    ),
  );
}

void main() {
  setUp(() => _pushedDuration = null);

  group('AppTheme.pageTransitions', () {
    test('iOS and macOS keep the Cupertino builder', () {
      final builders = AppTheme.pageTransitions().builders;

      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
      expect(
        builders[TargetPlatform.macOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
    });

    test('every other platform gets the fade-through builder', () {
      final builders = AppTheme.pageTransitions().builders;

      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.fuchsia,
      ]) {
        expect(builders[platform], isA<FadeThroughPageTransitionsBuilder>());
        expect(builders[platform]!.transitionDuration, Motion.long);
      }
    });

    test('reduced motion pins both builders to zero', () {
      final builders = AppTheme.pageTransitions(reduceMotion: true).builders;

      expect(
          builders[TargetPlatform.android]!.transitionDuration, Duration.zero);
      expect(
        builders[TargetPlatform.iOS]!.transitionDuration,
        Duration.zero,
      );
      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
    });

    test('an animated app keeps the Cupertino route duration', () {
      final builders = AppTheme.pageTransitions().builders;

      expect(
        builders[TargetPlatform.iOS]!.transitionDuration,
        isNot(Duration.zero),
      );
    });
  });

  group('FadeThroughPageTransitionsBuilder', () {
    testWidgets('with a duration it fades and scales the child',
        (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      );

      const builder = FadeThroughPageTransitionsBuilder();
      final route = MaterialPageRoute<void>(
        builder: (_) => const SizedBox.shrink(),
      );
      const child = SizedBox(key: Key('child'));

      final result = builder.buildTransitions(
        route,
        captured,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(1),
        child,
      );

      expect(result, isA<FadeTransition>());
      final outer = result as FadeTransition;
      expect(outer.child, isA<FadeTransition>());
      expect((outer.child! as FadeTransition).child, isA<ScaleTransition>());
    });

    testWidgets('with a zero duration it returns the child untouched',
        (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      );

      const builder = FadeThroughPageTransitionsBuilder(
        duration: Duration.zero,
      );
      final route = MaterialPageRoute<void>(
        builder: (_) => const SizedBox.shrink(),
      );
      const child = SizedBox(key: Key('child'));

      final result = builder.buildTransitions(
        route,
        captured,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(1),
        child,
      );

      expect(builder.transitionDuration, Duration.zero);
      expect(identical(result, child), isTrue);
    });

    testWidgets('an animated app pushes routes over Motion.long',
        (tester) async {
      await tester.pumpWidget(_app());
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      expect(_pushedDuration, Motion.long);
    });

    testWidgets('a reduced motion app pushes routes over zero', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

      await tester.pumpWidget(_app());
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      expect(_pushedDuration, Duration.zero);
    });

    testWidgets('iOS Reduce Motion zeroes the fade-through path',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

      await tester.pumpWidget(_app());
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      expect(_pushedDuration, Duration.zero);
    });

    testWidgets('iOS Reduce Motion zeroes the Cupertino path', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

      await tester.pumpWidget(_app(platform: TargetPlatform.iOS));
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();

      expect(_pushedDuration, Duration.zero);
    });
  });
}
