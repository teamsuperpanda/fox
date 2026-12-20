import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/main.dart' as app;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The home page keeps the add button wiggling forever, so pumpAndSettle
  // would never return: every wait below is a bounded pump loop instead.
  const step = Duration(milliseconds: 100);

  Future<void> pumpUntilVisible(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 15),
    String? reason,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isNotEmpty) {
        // One more frame so the widget is laid out and hit-testable.
        await tester.pump(step);
        return;
      }
      await tester.pump(step);
    }
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
        .where((text) => text.isNotEmpty)
        .join(' | ');
    fail('Timed out after $timeout waiting for ${reason ?? finder.toString()}. '
        'Visible text: $texts');
  }

  Future<void> pumpFrames(WidgetTester tester, {int count = 10}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(step);
    }
  }

  Future<void> pumpUntilGone(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isEmpty) return;
      await tester.pump(step);
    }
    fail('Timed out after $timeout waiting for $finder to go away.');
  }

  // One test, end to end: the app owns a real Hive database, so the scenario
  // cleans up after itself instead of leaking state into later runs.
  testWidgets('create, save, reopen, pin, delete and undo a note',
      (tester) async {
    const title = 'Integration note';

    app.main();
    await tester.pump();
    await pumpUntilVisible(tester, find.byIcon(Icons.add),
        reason: 'the home page');

    // A fresh install opens the welcome over the list, so dismiss it the way
    // a first-run user does before the list is reachable.
    final skip = find.text('Skip');
    if (skip.evaluate().isNotEmpty) {
      await tester.tap(skip);
      await pumpUntilGone(tester, skip);
    }
    await pumpFrames(tester);

    // The title is hidden on phone widths, so assert the create action instead.
    expect(find.byIcon(Icons.add), findsOneWidget);

    // Create.
    await tester.tap(find.byIcon(Icons.add));
    await pumpUntilVisible(tester, find.byTooltip('Save note'),
        reason: 'the note editor');

    await tester.enterText(find.byType(TextField).first, title);
    await tester.pump();

    await tester.tap(find.byTooltip('Save note'));
    await pumpUntilVisible(tester, find.byIcon(Icons.add),
        reason: 'the home page after saving');
    await pumpFrames(tester);

    expect(find.text(title), findsOneWidget);

    // Reopen and pin.
    await tester.tap(find.text(title));
    await pumpUntilVisible(tester, find.byIcon(Icons.push_pin_outlined),
        reason: 'the reopened note');

    await tester.tap(find.byIcon(Icons.push_pin_outlined));
    await pumpUntilVisible(tester, find.byIcon(Icons.push_pin),
        reason: 'the pinned state');
    await pumpFrames(tester, count: 3);

    await tester.tap(find.byTooltip('Note actions'));
    await pumpFrames(tester);
    await tester.tap(find.text('Save and close'));
    await pumpUntilVisible(tester, find.byIcon(Icons.add),
        reason: 'the home page after saving the pin');
    await pumpFrames(tester);

    // Delete.
    await tester.tap(find.text(title));
    await pumpUntilVisible(tester, find.byTooltip('Note actions'),
        reason: 'the reopened note before deleting');

    await tester.tap(find.byTooltip('Note actions'));
    await pumpFrames(tester);
    await tester.tap(find.text('Delete'));
    await pumpUntilVisible(tester, find.text('Delete'),
        reason: 'the delete confirmation');

    await tester.tap(find.text('Delete'));
    // The undo snackbar is shown once the delete has resolved, so waiting for
    // it is more reliable than a fixed number of frames after the pop.
    await pumpUntilVisible(tester, find.text('Note deleted'),
        reason: 'the delete snackbar');
    await pumpUntilVisible(tester, find.byIcon(Icons.add),
        reason: 'the home page after deleting');

    expect(find.text(title), findsNothing);

    // Let the snackbar finish sliding in before tapping its action.
    await pumpFrames(tester, count: 5);

    // Undo restores the note.
    await tester.tap(find.text('Undo'));
    await pumpUntilVisible(tester, find.text(title),
        reason: 'the restored note');

    // Delete again so the device database is left empty for the next run.
    await tester.tap(find.text(title));
    await pumpUntilVisible(tester, find.byTooltip('Note actions'),
        reason: 'the reopened note before the final delete');

    await tester.tap(find.byTooltip('Note actions'));
    await pumpFrames(tester);
    await tester.tap(find.text('Delete'));
    await pumpUntilVisible(tester, find.text('Delete'),
        reason: 'the final delete confirmation');

    await tester.tap(find.text('Delete'));
    await pumpUntilVisible(tester, find.text('Note deleted'),
        reason: 'the final delete snackbar');
    await pumpUntilVisible(tester, find.byIcon(Icons.add),
        reason: 'the home page after the final delete');

    expect(find.text(title), findsNothing);
  });
}
