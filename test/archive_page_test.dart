import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/archive_page.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';

import 'test_helpers.dart';

class _FailWriteRepo extends MemoryRepo {
  bool failWrites = false;

  @override
  Future<void> upsert(Note note) {
    if (failWrites) return Future.error(StateError('write failed'));
    return super.upsert(note);
  }
}

Future<NotesController> _archiveController(MemoryRepo repo) async {
  await repo.upsert(makeNote(
    id: 'older',
    title: 'Older',
    archivedAt: DateTime.utc(2026),
  ));
  await repo.upsert(makeNote(
    id: 'newer',
    title: 'Newer',
    archivedAt: DateTime.utc(2026, 2),
  ));
  final controller = NotesController(repo);
  await controller.load();
  return controller;
}

void main() {
  testWidgets('shows the empty state with nothing archived', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();

    await tester.pumpWidget(buildTestApp(ArchivePage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('No archived notes'), findsOneWidget);
  });

  testWidgets('the help button explains what archive does', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();

    await tester.pumpWidget(buildTestApp(ArchivePage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('About archived notes'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.textContaining('hidden from the main list and search'),
      findsOneWidget,
    );

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('lists the newest archive first whatever the stored order',
      (tester) async {
    final controller = await _archiveController(MemoryRepo());

    await tester.pumpWidget(buildTestApp(ArchivePage(controller: controller)));
    await tester.pumpAndSettle();

    expect(
      tester.widgetList<ListTile>(find.byType(ListTile)).map(
            (tile) => (tile.title! as Text).data,
          ),
      ['Newer', 'Older'],
    );
  });

  testWidgets('restoring a note returns it to the main list', (tester) async {
    final controller = await _archiveController(MemoryRepo());

    await tester.pumpWidget(buildTestApp(ArchivePage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.unarchive_outlined).first);
    await tester.pumpAndSettle();

    expect(controller.archivedNotes.map((note) => note.title), ['Older']);
    expect(controller.notes.map((note) => note.title), ['Newer']);
  });

  testWidgets('a failed restore offers a retry', (tester) async {
    final repo = _FailWriteRepo();
    final controller = await _archiveController(repo);
    repo.failWrites = true;

    await tester.pumpWidget(buildTestApp(ArchivePage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.unarchive_outlined).first);
    await tester.pumpAndSettle();

    expect(
        find.textContaining('Could not restore archived note'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(controller.archivedNotes, hasLength(2));
  });
}
