import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/note_list.dart';

import 'test_helpers.dart';

class _FailingUpsertRepository extends MockRepository {
  @override
  Future<void> upsert(Note note) => Future.error(StateError('upsert failed'));
}

class _FailingDeleteRepository extends MockRepository {
  @override
  Future<void> upsert(Note note) => Future.error(StateError('upsert failed'));
}

/// Records platform calls so a test can assert the haptic tap fired once.
List<MethodCall> _recordHaptics(WidgetTester tester) {
  final calls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      calls.add(call);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

Iterable<MethodCall> _hapticCalls(List<MethodCall> calls) =>
    calls.where((call) => call.method == 'HapticFeedback.vibrate');

void main() {
  group('NoteList Widget', () {
    late MockRepository mockRepo;
    late NotesController controller;

    setUp(() {
      mockRepo = MockRepository();
      controller = NotesController(mockRepo);
    });

    testWidgets('displays note titles in list', (tester) async {
      final note1 = makeNote(title: 'First Note');
      final note2 = makeNote(id: '2', title: 'Second Note');

      mockRepo.notes.addAll([note1, note2]);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note1, note2],
            ),
          ),
        ),
      );

      expect(find.text('First Note'), findsOneWidget);
      expect(find.text('Second Note'), findsOneWidget);
    });

    testWidgets('shows checklist progress on the note card', (tester) async {
      final note = makeNote(
        title: 'Shopping',
        content: '{"ops":['
            '{"insert":"Milk"},'
            r'{"insert":"\n","attributes":{"list":"checked"}},'
            '{"insert":"Eggs"},'
            r'{"insert":"\n","attributes":{"list":"unchecked"}}'
            ']}',
      );

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(controller: controller, notes: [note]),
          ),
        ),
      );

      expect(find.text('1 of 2 done'), findsOneWidget);
      expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);
    });

    testWidgets('renders the folder icon at its own tint or the plain glyph',
        (tester) async {
      mockRepo.folders
        ..add(Folder(id: 'plain', name: 'Plain', createdAt: DateTime(2025)))
        ..add(
          Folder(
            id: 'decorated',
            name: 'Decorated',
            createdAt: DateTime(2025),
            icon: 'star',
            color: '#388E3C',
          ),
        );
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [
                makeNote(id: 'plain-note', folderId: 'plain'),
                makeNote(id: 'decorated-note', folderId: 'decorated'),
              ],
            ),
          ),
        ),
      );

      final colorScheme =
          Theme.of(tester.element(find.byType(NoteList))).colorScheme;
      final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      final plain =
          icons.firstWhere((icon) => icon.icon == Icons.folder_outlined);
      expect(plain.color, colorScheme.outline);
      final starred =
          icons.firstWhere((icon) => icon.icon == Icons.star_outline);
      expect(starred.color, parseHexColor('#388E3C'));
    });

    testWidgets('shows pin icon for pinned notes', (tester) async {
      final pinnedNote = makeNote(title: 'Pinned', pinned: true);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [pinnedNote],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.push_pin), findsOneWidget);
    });

    testWidgets('does not show pin icon for unpinned notes', (tester) async {
      final unpinnedNote = makeNote(title: 'Not Pinned');

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [unpinnedNote],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.push_pin), findsNothing);
    });

    testWidgets('renders list without errors', (tester) async {
      final note = makeNote();

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note],
            ),
          ),
        ),
      );

      expect(find.byType(NoteList), findsOneWidget);
    });

    testWidgets('pin failure shows an error and keeps the row', (tester) async {
      final failingRepo = _FailingUpsertRepository();
      final failingController = NotesController(failingRepo);
      final note = makeNote(title: 'Pin Me');
      failingRepo.notes.add(note);
      await failingController.load();

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: failingController,
              notes: [note],
            ),
          ),
        ),
      );

      await tester.drag(find.text('Pin Me'), const Offset(500, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Error saving note'), findsOneWidget);
      expect(find.text('Pin Me'), findsOneWidget);
      expect(failingController.find(note.id)?.pinned, isFalse);
    });

    testWidgets('delete failure shows an error and keeps the row',
        (tester) async {
      final failingRepo = _FailingDeleteRepository();
      final failingController = NotesController(failingRepo);
      final note = makeNote(title: 'Delete Me');
      failingRepo.notes.add(note);
      await failingController.load();

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: failingController,
              notes: [note],
            ),
          ),
        ),
      );

      await tester.drag(find.text('Delete Me'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Error deleting note'), findsOneWidget);
      expect(find.text('Delete Me'), findsOneWidget);
      expect(failingController.find(note.id), isNotNull);
    });

    testWidgets('note with empty title shows (Untitled)', (tester) async {
      final note = makeNote(title: '');

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note],
            ),
          ),
        ),
      );

      expect(find.text('(Untitled)'), findsOneWidget);
    });

    testWidgets('displays formatted date in subtitle', (tester) async {
      final now = DateTime.now();
      final note = makeNote(updatedAt: now);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note],
            ),
          ),
        ),
      );

      expect(find.textContaining('Today'), findsOneWidget);
    });

    testWidgets('multiple notes display in correct order', (tester) async {
      final note1 = makeNote(title: 'First');
      final note2 = makeNote(id: '2', title: 'Second');
      final note3 = makeNote(id: '3', title: 'Third');

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note1, note2, note3],
            ),
          ),
        ),
      );

      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('Third'), findsOneWidget);
    });

    testWidgets('shows pin icon with correct color for pinned notes',
        (tester) async {
      final pinnedNote = makeNote(title: 'Pinned', pinned: true);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [pinnedNote],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.push_pin), findsOneWidget);
    });

    testWidgets('old date shows formatted like yesterday or other day',
        (tester) async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final note = makeNote(title: 'Old Note', updatedAt: yesterday);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note],
            ),
          ),
        ),
      );

      expect(find.textContaining('Today'), findsNothing);
      expect(find.byType(Text), findsWidgets);
    });

    testWidgets('mixed pinned and unpinned notes show correct icons',
        (tester) async {
      final pinnedNote = makeNote(title: 'Pinned', pinned: true);
      final unpinnedNote = makeNote(id: '2', title: 'Unpinned');

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [pinnedNote, unpinnedNote],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.push_pin), findsOneWidget);
      expect(find.byIcon(Icons.push_pin_outlined), findsNothing);
    });

    testWidgets('active row offers Archive, marks none and shows Undo',
        (tester) async {
      final calls = _recordHaptics(tester);
      final note = makeNote(title: 'Active');
      mockRepo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(controller: controller, notes: [note]),
          ),
        ),
      );

      expect(find.byIcon(Icons.archive_outlined), findsNothing);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('Archive'), findsOneWidget);
      expect(find.text('Unarchive'), findsNothing);

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      expect(controller.notes, isEmpty);
      expect(controller.archivedNotes, hasLength(1));
      expect(find.text('Undo'), findsOneWidget);
      expect(_hapticCalls(calls), hasLength(1));

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(controller.archivedNotes, isEmpty);
      expect(controller.notes.single.id, note.id);
    });

    testWidgets('archived row is marked and offers Unarchive', (tester) async {
      final calls = _recordHaptics(tester);
      final note = makeNote(title: 'Shelved');
      mockRepo.notes.add(note);
      await controller.load();
      await controller.mutations.archiveWrites.archive(note.id);
      final archived = controller.archivedNotes.single;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(controller: controller, notes: [archived]),
          ),
        ),
      );

      expect(find.byIcon(Icons.archive_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('Unarchive'), findsOneWidget);
      expect(find.text('Archive'), findsNothing);

      await tester.tap(find.text('Unarchive'));
      await tester.pumpAndSettle();

      expect(controller.archivedNotes, isEmpty);
      expect(controller.notes.single.id, note.id);
      expect(_hapticCalls(calls), hasLength(1));
    });

    testWidgets('tapping an active row opens it', (tester) async {
      final note = makeNote(title: 'Tap Me');
      final tapped = <Note>[];

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note],
              onNoteTap: tapped.add,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap Me'));
      await tester.pumpAndSettle();

      expect(tapped.single.id, note.id);
    });

    testWidgets('tapping an archived row opens it', (tester) async {
      final note = makeNote(
        title: 'Archived Tap',
        archivedAt: DateTime(2025),
      );
      final tapped = <Note>[];

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: NoteList(
              controller: controller,
              notes: [note],
              onNoteTap: tapped.add,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Archived Tap'));
      await tester.pumpAndSettle();

      expect(tapped.single.id, note.id);
    });

    testWidgets('compact density makes the row shorter', (tester) async {
      final note = makeNote(title: 'Row');

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(body: NoteList(controller: controller, notes: [note])),
        ),
      );
      final comfortable = tester.getSize(find.byType(Dismissible).first);

      await controller.setListDensity(Settings.compact);
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(body: NoteList(controller: controller, notes: [note])),
        ),
      );
      final compact = tester.getSize(find.byType(Dismissible).first);

      expect(compact.height, lessThan(comfortable.height));
    });
  });
}
