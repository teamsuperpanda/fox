import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder_appearance.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/folders_dialog.dart';

import 'test_helpers.dart';

void main() {
  group('FoldersDialog', () {
    late NotesController controller;
    late AppLocalizations l10n;

    setUp(() async {
      controller = NotesController(MemoryRepo());
      await controller.load();
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    testWidgets('shows All Notes and Unfiled options', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('All Notes'), findsOneWidget);
      expect(find.text('Unfiled'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
    });

    testWidgets('can add a folder', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Work');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('Work'), findsOneWidget);
      expect(controller.folders.length, 1);
      expect(controller.folders.first.name, 'Work');
    });

    testWidgets('Close button dismisses dialog', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Folders'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(find.text('Folders'), findsNothing);
    });

    testWidgets('tapping All Notes clears folder filter', (tester) async {
      await controller.mutations.folderWrites.addFolder('TestFolder');
      await controller.setSelectedFolder(controller.folders.first.id);
      expect(controller.selectedFolderId, isNotNull);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('All Notes'));
      await tester.pumpAndSettle();

      expect(controller.selectedFolderId, isNull);
    });

    testWidgets('a failed filter write neither throws nor clears the filter',
        (tester) async {
      final settings = ArmableSettingsService();
      final failing = NotesController(
        MemoryRepo(),
        settingsRepository: settings,
      );
      await failing.load();
      await failing.mutations.folderWrites.addFolder('TestFolder');
      await failing.setSelectedFolder(failing.folders.first.id);
      settings.failFolderWrites = true;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: failing),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('All Notes'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(failing.selectedFolderId, failing.folders.first.id);
    });

    testWidgets('rejects a folder name over the limit', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'a' * (AppConstants.maxFolderNameLength + 1),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Too long: maximum ${AppConstants.maxFolderNameLength} characters',
        ),
        findsOneWidget,
      );
      expect(controller.folders, isEmpty);
    });

    testWidgets('rejects renaming a folder over the limit', (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).last,
        'a' * (AppConstants.maxFolderNameLength + 1),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Rename'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Too long: maximum ${AppConstants.maxFolderNameLength} characters',
        ),
        findsOneWidget,
      );
      expect(controller.folders.single.name, 'Work');
    });

    testWidgets('delete folder offers undo that restores it', (tester) async {
      await controller.mutations.folderWrites.addFolder('Temporary');
      final folderId = controller.folders.first.id;
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Folder deleted'), findsOneWidget);
      expect(controller.folders, isEmpty);

      // The snackbar sits behind the dialog barrier, so dismiss the dialog
      // first, as a user would.
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(controller.folders.single.id, folderId);
    });

    testWidgets('announces each folder name once', (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final labels = collectSemanticsLabels(tester, find.byType(AlertDialog));
      expect(labels.where((label) => label.contains('Work')), hasLength(1));
      expect(
          labels.where((label) => label.contains('All Notes')), hasLength(1));
      // The hardcoded English "Folder: ..." label must be gone.
      expect(labels.where((label) => label.startsWith('Folder:')), isEmpty);

      semantics.dispose();
    });

    testWidgets('rejects a duplicate folder name on create', (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), ' work ');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(
          find.text('A folder with this name already exists'), findsOneWidget);
      expect(controller.folders, hasLength(1));
    });

    testWidgets('rejects renaming a folder to an existing name',
        (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.mutations.folderWrites.addFolder('Play');
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, 'WORK');
      await tester.tap(find.widgetWithText(TextButton, 'Rename'));
      await tester.pumpAndSettle();

      expect(
          find.text('A folder with this name already exists'), findsOneWidget);
      expect(controller.folders.map((f) => f.name), ['Work', 'Play']);
    });

    testWidgets('tapping Unfiled sets unfiled filter', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Unfiled'));
      await tester.pumpAndSettle();

      expect(controller.selectedFolderId, equals(AppConstants.unfiledFolderId));
    });

    testWidgets('nested folders show a breadcrumb in the list', (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.mutations.folderWrites.addFolder(
        'Recipes',
        parentId: controller.rootFolders.single.id,
      );

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Work / Recipes'), findsOneWidget);
    });

    testWidgets('can add a subfolder from a folder menu', (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Subfolder'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, 'Recipes');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(controller.rootFolders.single.name, 'Work');
      expect(
          controller.childFolders(controller.rootFolders.single.id).single.name,
          'Recipes');
    });

    testWidgets('setFolderAppearance stores an icon and colour',
        (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      final folder = controller.folders.single;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.work_outline));
      await tester.pump();
      await tester.tap(find.byTooltip('Purple'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final updated = controller.findFolder(folder.id)!;
      expect(updated.icon, 'work');
      expect(updated.color, '#AB47BC');
      expect(find.byIcon(Icons.work_outline), findsOneWidget);
    });

    testWidgets('names the icon and colour options instead of raw data',
        (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      final folder = controller.folders.single;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      expect(folder.id, isNotEmpty);
      for (final hex in folderColorOptions) {
        expect(find.byTooltip(folderColorLabel(l10n, hex)), findsOneWidget,
            reason: hex);
        expect(find.byTooltip(hex), findsNothing, reason: hex);
      }
      for (final name in folderIconOptions.keys) {
        expect(find.byTooltip(folderIconLabel(l10n, name)), findsOneWidget,
            reason: name);
        expect(find.byTooltip(name), findsNothing, reason: name);
      }
    });

    testWidgets('appearance dialog can clear an icon and colour',
        (tester) async {
      await controller.mutations.folderWrites.addFolder('Decorated');
      final folder = controller.folders.single;
      await controller.setFolderAppearance(
        folder.id,
        icon: 'work',
        color: '#AB47BC',
      );

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FoldersDialog(controller: controller),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('No icon'));
      await tester.pump();
      await tester.tap(find.byTooltip('No colour'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final updated = controller.findFolder(folder.id)!;
      expect(updated.icon, isNull);
      expect(updated.color, isNull);
    });
  });
}
