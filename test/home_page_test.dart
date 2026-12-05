import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/widgets/folder_drop_bar.dart';

import 'test_helpers.dart';

Widget _buildHome(
    {required NotesController controller, SettingsService? settingsService}) {
  return HomePage(
    controller: controller,
    settingsService: settingsService ?? SettingsService(),
  );
}

void main() {
  group('HomePage', () {
    late MockRepository mockRepo;
    late NotesController controller;

    setUp(() {
      mockRepo = MockRepository();
      controller = NotesController(mockRepo);
    });

    testWidgets('shows empty state when no notes exist', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();
      expect(find.text('No notes yet...'), findsOneWidget);
    });

    testWidgets('shows note in list when note exists', (tester) async {
      await controller.load();
      await controller.addOrUpdate(title: 'Test Note', content: Document());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();
      expect(find.text('Test Note'), findsOneWidget);
    });

    testWidgets('FAB opens note detail page', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(NoteDetailPage), findsOneWidget);
    });

    testWidgets('Search icon toggles search bar when notes exist',
        (tester) async {
      await controller.load();
      await controller.addOrUpdate(title: 'Test', content: Document());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();

      expect(find.byType(TextField), findsWidgets);
    });

    testWidgets('Folder icon opens folders dialog', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.folder_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Folders'), findsOneWidget);
    });

    testWidgets('a redundant drop shows no snackbar and keeps undo',
        (tester) async {
      controller = NotesController(MemoryRepo());
      await controller.load();
      await controller.addFolder('Work');
      final work = controller.folders.single;
      await controller.addOrUpdate(
        title: 'File me',
        content: Document(),
        folderId: work.id,
      );
      final note = controller.notes.single;

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      final dropBar = tester.widget<FolderDropBar>(find.byType(FolderDropBar));

      // A real move shows the snackbar and makes undo available.
      await dropBar.onMove(note, null);
      await tester.pump();
      expect(find.text('Note moved'), findsOneWidget);
      expect(controller.canUndoMove, isTrue);
      expect(controller.find(note.id)?.folderId, isNull);

      // Dismiss the snackbar so a new one would be detectable.
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .hideCurrentSnackBar();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Note moved'), findsNothing);

      // Dropping the note on the folder it is already in is a no-op.
      await dropBar.onMove(note, null);
      await tester.pump();
      expect(find.text('Note moved'), findsNothing);
      expect(controller.canUndoMove, isTrue);

      // Undo still reverts the real move.
      await controller.undoMove();
      expect(controller.find(note.id)?.folderId, work.id);
    });

    testWidgets('Tune icon is present on home page', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.byIcon(Icons.tune), findsOneWidget);
    });
  });
}
