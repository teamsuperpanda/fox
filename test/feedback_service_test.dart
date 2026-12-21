import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/theme/app_theme.dart';

import 'test_helpers.dart';

Widget _trigger(void Function(BuildContext context) action) {
  return buildTestApp(
    Scaffold(
      body: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => action(context),
          child: const Text('Go'),
        ),
      ),
    ),
  );
}

void main() {
  group('FeedbackService', () {
    testWidgets('success shows the message', (tester) async {
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().success(context, 'Saved');
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('error shows the message and offers retry', (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().error(
            context,
            'Save failed',
            retryLabel: 'Retry',
            onRetry: () => retried++,
          );
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(find.text('Save failed'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(retried, 1);
    });

    testWidgets('error without a retry callback has no action', (tester) async {
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().error(context, 'Save failed');
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(find.text('Save failed'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('undo action runs and hides the snackbar', (tester) async {
      var undone = false;
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().undo(
            context,
            message: 'Deleted',
            actionLabel: 'Undo',
            onUndo: () async {
              undone = true;
              return true;
            },
          );
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(find.text('Deleted'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(undone, isTrue);
      expect(find.text('Deleted'), findsNothing);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('expired undo hides the snackbar without restoring',
        (tester) async {
      var undoRan = false;
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().undo(
            context,
            message: 'Deleted',
            actionLabel: 'Undo',
            onUndo: () async {
              undoRan = true;
              return false;
            },
          );
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(undoRan, isTrue);
      expect(find.text('Deleted'), findsNothing);
    });
  });

  group('snackbar actions and durations', () {
    testWidgets('retry that reports another snackbar keeps the new one',
        (tester) async {
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().error(
            context,
            'First failed',
            retryLabel: 'Retry',
            onRetry: () {
              const FeedbackService().error(
                context,
                'Second failed',
                retryLabel: 'Retry',
                onRetry: () {},
              );
            },
          );
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(find.text('First failed'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('First failed'), findsNothing);
      expect(find.text('Second failed'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('an action runs once even when activated twice',
        (tester) async {
      var actions = 0;
      await tester.pumpWidget(
        _trigger((context) {
          const FeedbackService().action(
            context,
            message: 'Sample note added',
            actionLabel: 'Remove sample note',
            onAction: () => actions++,
          );
        }),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Remove sample note'),
      );
      button.onPressed!();
      button.onPressed!();
      await tester.pumpAndSettle();

      expect(actions, 1);
    });

    testWidgets('message keeps 4s, error keeps 5s unless overridden',
        (tester) async {
      await tester.pumpWidget(
        _trigger((context) => const FeedbackService().message(context, 'Four')),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        const Duration(seconds: 4),
      );

      await tester.pumpWidget(
        _trigger(
          (context) => const FeedbackService().error(context, 'Five'),
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        const Duration(seconds: 5),
      );

      await tester.pumpWidget(
        _trigger(
          (context) => const FeedbackService().error(
            context,
            'Four again',
            duration: Duration(seconds: 4),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        const Duration(seconds: 4),
      );
    });
  });

  group('snackbar layout', () {
    testWidgets('message and action sit on one compact row when they fit',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var removed = false;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => const FeedbackService().action(
                  context,
                  message: 'Sample note added',
                  actionLabel: 'Remove sample note',
                  onAction: () => removed = true,
                ),
                child: const Text('Go'),
              ),
            ),
          ),
          theme: AppTheme.light(const Color(0xFF7A9E7E)),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      final message = tester.getRect(find.text('Sample note added'));
      final action = tester.getRect(find.text('Remove sample note'));
      final snackBar = tester.getRect(find.byType(SnackBar));
      expect(
          (message.center.dy - action.center.dy).abs(), lessThanOrEqualTo(1.5));
      expect(snackBar.height, lessThan(80));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Remove sample note'));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
      expect(find.text('Sample note added'), findsNothing);
    });

    testWidgets('stacks neatly at 320 px and 200% text with a long label',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var removed = false;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => const FeedbackService().action(
                  context,
                  message: 'Sample note added to this folder',
                  actionLabel: 'Remove sample note from this device',
                  onAction: () => removed = true,
                ),
                child: const Text('Go'),
              ),
            ),
          ),
          theme: AppTheme.light(const Color(0xFF7A9E7E)),
          textScaler: const TextScaler.linear(2),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final message =
          tester.getRect(find.text('Sample note added to this folder'));
      final action =
          tester.getRect(find.text('Remove sample note from this device'));
      final snackBar = tester.getRect(find.byType(SnackBar));
      expect(action.top, greaterThanOrEqualTo(message.bottom));
      expect(snackBar.height, lessThan(220));
      expect(snackBar.left, greaterThanOrEqualTo(0));
      expect(snackBar.right, lessThanOrEqualTo(320));

      await tester.tap(find.text('Remove sample note from this device'));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
    });

    testWidgets('lays out from the right in an RTL locale without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var removed = false;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => const FeedbackService().action(
                  context,
                  message: 'Sample note added',
                  actionLabel: 'Remove sample note',
                  onAction: () => removed = true,
                ),
                child: const Text('Go'),
              ),
            ),
          ),
          locale: const Locale('he'),
          theme: AppTheme.light(const Color(0xFF7A9E7E)),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final message = tester.getRect(find.text('Sample note added'));
      final action = tester.getRect(find.text('Remove sample note'));
      final snackBar = tester.getRect(find.byType(SnackBar));
      expect(
        (message.center.dy - action.center.dy).abs(),
        lessThanOrEqualTo(1.5),
      );
      expect(action.right, lessThanOrEqualTo(message.left));
      expect(snackBar.left, greaterThanOrEqualTo(0));
      expect(snackBar.right, lessThanOrEqualTo(360));

      await tester.tap(find.text('Remove sample note'));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
    });

    testWidgets('app theme gives snackbars the floating rounded style', (
      tester,
    ) async {
      final theme = AppTheme.light(const Color(0xFF7A9E7E));
      expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
      expect(theme.snackBarTheme.elevation, 4);
      expect(
        theme.snackBarTheme.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      );
      expect(theme.snackBarTheme.insetPadding, isNotNull);
    });
  });
}
