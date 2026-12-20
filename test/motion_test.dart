import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/theme/motion.dart';

void main() {
  group('Motion.duration', () {
    testWidgets('returns the token when animations are allowed',
        (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(Motion.duration(captured, Motion.medium), Motion.medium);
    });

    testWidgets('returns zero when the platform asks for reduced motion',
        (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(Motion.duration(captured, Motion.long), Duration.zero);
    });

    testWidgets('returns zero when iOS Reduce Motion is on', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(reduceMotion: true),
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(Motion.duration(captured, Motion.long), Duration.zero);
    });
  });

  test('the token set is three durations and two curves', () {
    expect(
      [Motion.short, Motion.medium, Motion.long],
      [
        Duration(milliseconds: 120),
        Duration(milliseconds: 240),
        Duration(milliseconds: 400)
      ],
    );
    expect(Motion.decelerate, isNot(Motion.accelerate));
  });
}
