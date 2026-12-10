import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/trash_page.dart';
import 'package:intl/intl.dart';

import 'test_helpers.dart';

class _FailWriteRepo extends MemoryRepo {
  bool failWrites = false;

  @override
  Future<void> upsert(Note note) {
    if (failWrites) return Future.error(StateError('write failed'));
    return super.upsert(note);
  }
}

class _FailDeleteRepo extends MemoryRepo {
  bool failDeletes = false;

  @override
  Future<void> delete(String id) {
    if (failDeletes) return Future.error(StateError('delete failed'));
    return super.delete(id);
  }
}

Future<NotesController> _trashController(
  MemoryRepo repo, {
  DateTime? deletedAt,
}) async {
  await repo.upsert(makeNote(
    id: 'trashed',
    title: 'Doomed',
    deletedAt: deletedAt ?? DateTime.now(),
  ));
  final controller = NotesController(repo);
  await controller.load();
  return controller;
}

void main() {
  testWidgets('shows the delete time in the app locale', (tester) async {
    final deletedAt = DateTime.now().subtract(const Duration(days: 1));
    final controller = await _trashController(
      MemoryRepo(),
      deletedAt: deletedAt,
    );

    await tester.pumpWidget(
      buildTestApp(TrashPage(controller: controller),
          locale: const Locale('de')),
    );
    await tester.pumpAndSettle();

    final expected = DateFormat.yMMMd('de').add_jm().format(deletedAt);
    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('permanent delete dismisses a stale undo snackbar',
      (tester) async {
    final controller = await _trashController(MemoryRepo());

    await tester.pumpWidget(buildTestApp(TrashPage(controller: controller)));
    await tester.pumpAndSettle();

    ScaffoldMessenger.of(tester.element(find.byType(TrashPage))).showSnackBar(
      const SnackBar(content: Text('Note deleted')),
    );
    await tester.pump();
    expect(find.text('Note deleted'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_forever));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(controller.trash, isEmpty);
    expect(find.text('Note deleted'), findsNothing);
  });

  testWidgets('a failed restore shows an error', (tester) async {
    final repo = _FailWriteRepo();
    final controller = await _trashController(repo);
    repo.failWrites = true;

    await tester.pumpWidget(buildTestApp(TrashPage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.restore_from_trash));
    await tester.pumpAndSettle();

    expect(find.textContaining('Error restoring note'), findsOneWidget);
    expect(controller.trash, hasLength(1));
  });

  testWidgets('a failed permanent delete shows an error', (tester) async {
    final repo = _FailDeleteRepo();
    final controller = await _trashController(repo);
    repo.failDeletes = true;

    await tester.pumpWidget(buildTestApp(TrashPage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_forever));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Error deleting note'), findsOneWidget);
    expect(controller.trash, hasLength(1));
  });

  testWidgets('a failed empty trash shows an error', (tester) async {
    final repo = _FailDeleteRepo();
    final controller = await _trashController(repo);
    repo.failDeletes = true;

    await tester.pumpWidget(buildTestApp(TrashPage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_sweep));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Error emptying trash'), findsOneWidget);
  });
}
