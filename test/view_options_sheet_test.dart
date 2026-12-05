import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/widgets/view_options_sheet.dart';

import 'test_helpers.dart';

/// Settings service whose writes stay pending until [finish] completes, so a
/// test can dispose the sheet in the middle of a write.
///
/// Create it inside the test body: its completers must live in the test's
/// fake-async zone or the continuations never run.
class _BlockingSettingsService extends SettingsService {
  final started = Completer<void>();
  final finish = Completer<void>();

  Future<void> _blockThenApply(Future<void> Function() apply) async {
    if (!started.isCompleted) started.complete();
    await finish.future;
    await apply();
  }

  @override
  Future<void> setSortBy(String value) =>
      _blockThenApply(() => super.setSortBy(value));

  @override
  Future<void> setShowTags(bool show) =>
      _blockThenApply(() => super.setShowTags(show));
}

/// Settings service whose writes always fail.
class _FailingSettingsService extends SettingsService {
  @override
  Future<void> setSortBy(String value) async => throw StateError('disk full');

  @override
  Future<void> setShowTags(bool show) async => throw StateError('disk full');
}

void main() {
  group('ViewOptionsSheet', () {
    Future<void> openSheet(
      WidgetTester tester,
      SettingsService settings,
    ) async {
      final controller = NotesController(
        MemoryRepo(),
        settingsRepository: settings,
      );
      await controller.load();
      await tester.pumpWidget(
        buildTestApp(
          ViewOptionsSheet(
            controller: controller,
            accentColorOptions: accentColorOptions,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Disposes the sheet while its write is still pending, then lets the write
    /// finish. Without a mounted guard the `setDialogState` continuation throws.
    Future<void> dismissDuringWrite(
      WidgetTester tester,
      _BlockingSettingsService settings,
    ) async {
      await tester.pumpWidget(buildTestApp(const SizedBox.shrink()));
      await tester.pump();

      settings.finish.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    }

    testWidgets('dismissing during a delayed switch write does not throw',
        (tester) async {
      final settings = _BlockingSettingsService();
      await openSheet(tester, settings);

      await tester.tap(find.text('Show Tags'));
      await tester.pump();
      await settings.started.future;

      await dismissDuringWrite(tester, settings);
    });

    testWidgets('dismissing during a delayed sort write does not throw',
        (tester) async {
      final settings = _BlockingSettingsService();
      await openSheet(tester, settings);

      await tester.tap(find.text('Title (A-Z)'));
      await tester.pump();
      await settings.started.future;

      await dismissDuringWrite(tester, settings);
    });

    testWidgets('a failed write shows the error banner inside the sheet',
        (tester) async {
      await openSheet(tester, _FailingSettingsService());

      await tester.tap(find.text('Show Tags'));
      await tester.pumpAndSettle();

      expect(find.text('Could not save your changes. Please try again.'),
          findsOneWidget);
    });
  });
}
