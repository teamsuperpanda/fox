import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/folder_drop_bar.dart';

import 'test_helpers.dart';

void main() {
  group('FolderDropBar', () {
    late MemoryRepo repo;
    late NotesController controller;
    late List<String?> moves;

    setUp(() async {
      moves = <String?>[];
      repo = MemoryRepo();
      controller = NotesController(repo);
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.mutations.folderWrites
          .addFolder('Recipes', parentId: controller.folders.single.id);
    });

    Widget subject() {
      final note = makeNote(id: 'note-1', title: 'Drag me');
      return buildTestApp(
        Scaffold(
          body: Column(
            children: [
              FolderDropBar(
                controller: controller,
                onMove: (Note note, String? folderId) async {
                  moves.add(folderId);
                },
              ),
              LongPressDraggable<Note>(
                data: note,
                feedback: const Material(child: Text('Drag me')),
                child: const Text('Drag me'),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('shows a chip per folder with a breadcrumb for children',
        (tester) async {
      await tester.pumpWidget(subject());

      expect(find.text('Unfiled'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Work / Recipes'), findsOneWidget);
    });

    testWidgets('long-press dragging a note onto a chip files it',
        (tester) async {
      await tester.pumpWidget(subject());

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Drag me')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.moveTo(tester.getCenter(find.text('Work / Recipes')));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(moves,
          [controller.childFolders(controller.folders.first.id).single.id]);
    });

    testWidgets('draws each folder with its own icon and colour',
        (tester) async {
      final work = controller.rootFolders.first;
      await controller.setFolderAppearance(
        work.id,
        icon: 'star',
        color: '#388E3C',
      );
      await tester.pumpWidget(subject());

      final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      // Unfiled keeps the plain note glyph, the decorated folder its star.
      expect(icons.any((icon) => icon.icon == Icons.notes), isTrue);
      final star = icons.firstWhere((icon) => icon.icon == Icons.star_outline);
      expect(star.color, parseHexColor('#388E3C'));
      // The undecorated child keeps the plain folder glyph.
      expect(icons.any((icon) => icon.icon == Icons.folder), isTrue);
    });

    testWidgets('an undecorated folder keeps the chip tint', (tester) async {
      await tester.pumpWidget(subject());

      final colorScheme =
          Theme.of(tester.element(find.text('Work'))).colorScheme;
      final folder = tester
          .widgetList<Icon>(find.byType(Icon))
          .firstWhere((icon) => icon.icon == Icons.folder);
      expect(folder.color, colorScheme.onSurfaceVariant);
    });
  });
}
