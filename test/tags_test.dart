import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/widgets/tags_dialog.dart';

import 'test_helpers.dart';

class _FailingWritesSettingsService extends SettingsService {
  bool failWrites = false;

  @override
  Future<void> save(Settings settings) {
    if (failWrites) return Future.error(StateError('write failed'));
    return super.save(settings);
  }
}

Widget _buildHome(NotesController controller) => HomePage(
      controller: controller,
    );

/// Dialogs need a [Scaffold] ancestor to show a snackbar.
Widget _dialogHost(Widget dialog) => Scaffold(
      body: Center(child: dialog),
    );

void main() {
  group('NotesController tags', () {
    late MemoryRepo repo;
    late NotesController controller;

    setUp(() async {
      repo = MemoryRepo();
      controller = NotesController(repo);
      await controller.load();
    });

    test('tagCounts counts notes per tag, highest first', () async {
      await controller.mutations.addOrUpdate(
        title: 'One',
        content: noteContent(),
        tags: ['work', 'urgent'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Two',
        content: noteContent(),
        tags: ['work'],
      );

      expect(controller.tagCounts, {'work': 2, 'urgent': 1});
      expect(controller.allTags, ['work', 'urgent']);
    });

    test('tagCounts is empty when no note has tags', () async {
      await controller.mutations
          .addOrUpdate(title: 'Plain', content: noteContent());
      expect(controller.tagCounts, isEmpty);
    });

    test('tagCounts includes a tag only an archived note carries', () async {
      await controller.mutations.addOrUpdate(
        title: 'Shelved',
        content: noteContent(),
        tags: ['filed'],
      );
      final id = controller.notes.single.id;
      await controller.mutations.archiveWrites.archive(id);

      expect(controller.tagCounts, {'filed': 1});
    });

    test('deleteTag also clears it from an archived note', () async {
      await controller.mutations.addOrUpdate(
        title: 'Shelved',
        content: noteContent(),
        tags: ['work', 'keep'],
      );
      final id = controller.notes.single.id;
      await controller.mutations.archiveWrites.archive(id);

      await controller.mutations.deleteTag('work');

      expect(controller.archivedNotes.single.tags, ['keep']);
      expect(controller.tagCounts, {'keep': 1});
    });

    test('renameTag also renames it on an archived note', () async {
      await controller.mutations.addOrUpdate(
        title: 'Shelved',
        content: noteContent(),
        tags: ['work'],
      );
      final id = controller.notes.single.id;
      await controller.mutations.archiveWrites.archive(id);

      await controller.mutations.renameTag('work', 'job');

      expect(controller.archivedNotes.single.tags, ['job']);

      await controller.mutations.archiveWrites.unarchive(id);
      expect(controller.notes.single.tags, ['job']);
    });

    test('setSelectedTag filters the list and notifies', () async {
      await controller.mutations.addOrUpdate(
        title: 'Work note',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Home note',
        content: noteContent(),
        tags: ['home'],
      );
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.setSelectedTag('WORK');
      expect(controller.selectedTag, 'work');
      expect(controller.notes.map((n) => n.title), ['Work note']);
      expect(notifications, 1);

      controller.setSelectedTag(null);
      expect(controller.notes.length, 2);
      expect(notifications, 2);
    });

    test('tag and folder filters combine', () async {
      await controller.mutations.folderWrites.addFolder('Projects');
      final folderId = controller.folders.single.id;
      await controller.mutations.addOrUpdate(
        title: 'Filed work',
        content: noteContent(),
        tags: ['work'],
        folderId: folderId,
      );
      await controller.mutations.addOrUpdate(
        title: 'Unfiled work',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Filed home',
        content: noteContent(),
        tags: ['home'],
        folderId: folderId,
      );

      await controller.setSelectedFolder(folderId);
      controller.setSelectedTag('work');

      expect(controller.notes.map((n) => n.title), ['Filed work']);
    });

    test('suggestTags needs two characters and matches prefixes', () async {
      await controller.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['work', 'workshop', 'home'],
      );

      expect(controller.suggestTags('w'), isEmpty);
      expect(controller.suggestTags('wo'), ['work', 'workshop']);
      expect(controller.suggestTags('WO'), ['work', 'workshop']);
      expect(
        controller.suggestTags('wo', exclude: ['work']),
        ['workshop'],
      );
    });

    test('renameTag merges duplicates across notes', () async {
      await controller.mutations.addOrUpdate(
        title: 'One',
        content: noteContent(),
        tags: ['work', 'keep'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Two',
        content: noteContent(),
        tags: ['work', 'wrk'],
      );

      await controller.mutations.renameTag('work', 'Wrk');

      final one = controller
          .find(controller.notes.firstWhere((n) => n.title == 'One').id)!;
      final two = controller
          .find(controller.notes.firstWhere((n) => n.title == 'Two').id)!;
      expect(one.tags, ['wrk', 'keep']);
      expect(two.tags, ['wrk']);
      expect(controller.tagCounts, {'wrk': 2, 'keep': 1});
    });

    test('hiding the tag filter clears an active tag filter', () async {
      await controller.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['work'],
      );
      controller.setSelectedTag('work');

      await controller.setShowTagFilter(false);

      expect(controller.showTagFilter, isFalse);
      expect(controller.selectedTag, isNull);
      expect(controller.settings.showTagFilter, isFalse);
    });

    test('a zero-count standalone tag cannot stay selected', () async {
      await controller.mutations.addTag('idea');

      controller.setSelectedTag('idea');

      expect(controller.selectedTag, isNull);
    });

    test('a tag cannot be selected while the filter row is hidden', () async {
      await controller.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.setShowTagFilter(false);

      controller.setSelectedTag('work');

      expect(controller.selectedTag, isNull);
    });

    test('failed tag filter toggle restores the selected tag', () async {
      final settings = _FailingWritesSettingsService();
      final failingController = NotesController(
        MemoryRepo(),
        settingsRepository: settings,
      );
      await failingController.load();
      await failingController.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['work'],
      );
      failingController.setSelectedTag('work');
      settings.failWrites = true;

      await expectLater(
        failingController.setShowTagFilter(false),
        throwsA(isA<StateError>()),
      );

      expect(failingController.showTagFilter, isTrue);
      expect(failingController.selectedTag, 'work');
    });

    test('renameTag restores standalone tags when the write fails', () async {
      final settings = _FailingWritesSettingsService();
      final failingController = NotesController(
        MemoryRepo(),
        settingsRepository: settings,
      );
      await failingController.load();
      await failingController.mutations.addTag('idea');
      settings.failWrites = true;

      await expectLater(
        failingController.mutations.renameTag('idea', 'thought'),
        throwsA(isA<StateError>()),
      );

      expect(failingController.tagCounts, {'idea': 0});
      expect(failingController.allTags, ['idea']);
    });

    test('deleteTag keeps a standalone tag when the write fails', () async {
      final settings = _FailingWritesSettingsService();
      final failingController = NotesController(
        MemoryRepo(),
        settingsRepository: settings,
      );
      await failingController.load();
      await failingController.mutations.addTag('idea');
      settings.failWrites = true;

      await expectLater(
        failingController.mutations.deleteTag('idea'),
        throwsA(isA<StateError>()),
      );

      expect(failingController.tagCounts, {'idea': 0});
    });

    test('renameTag moves an active tag filter to the new name', () async {
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['work'],
      );
      controller.setSelectedTag('work');

      await controller.mutations.renameTag('work', 'job');

      expect(controller.selectedTag, 'job');
      expect(controller.notes.single.tags, ['job']);
    });

    test('undoRenameTag restores the previous tags', () async {
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['work'],
      );

      await controller.mutations.renameTag('work', 'job');
      expect(controller.notes.single.tags, ['job']);

      await controller.mutations.undoRenameTag();
      expect(controller.notes.single.tags, ['work']);
      expect(controller.selectedTag, isNull);
    });

    test('renaming to the same name or an empty name is a no-op', () async {
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['work'],
      );
      final before = controller.notes.single;

      await controller.mutations.renameTag('work', 'WORK');
      await controller.mutations.renameTag('work', '   ');
      await controller.mutations.renameTag('missing', 'other');

      expect(controller.notes.single.updatedAt, before.updatedAt);
      expect(await controller.mutations.renameTag('work', 'WORK'), isFalse);
      expect(await controller.mutations.renameTag('work', 'job'), isTrue);
    });

    test('renameTag rejects a new name over the limit', () async {
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['work'],
      );
      final before = controller.notes.single;

      await expectLater(
        controller.mutations
            .renameTag('work', 'a' * (AppConstants.maxTagLength + 1)),
        throwsA(isA<ArgumentError>()),
      );

      expect(controller.notes.single.tags, ['work']);
      expect(controller.notes.single.updatedAt, before.updatedAt);
    });

    test('deleteTag removes the tag from every note', () async {
      await controller.mutations.addOrUpdate(
        title: 'One',
        content: noteContent(),
        tags: ['work', 'keep'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Two',
        content: noteContent(),
        tags: ['work'],
      );
      controller.setSelectedTag('work');

      await controller.mutations.deleteTag('work');

      expect(
        controller.notes.map((n) => n.tags),
        unorderedEquals([
          <String>[],
          ['keep']
        ]),
      );
      expect(controller.selectedTag, isNull);
      expect(controller.tagCounts, {'keep': 1});
    });

    test('clears the tag filter when its tag disappears', () async {
      await controller.mutations.addOrUpdate(
        title: 'Work',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Home',
        content: noteContent(),
        tags: ['home'],
      );
      controller.setSelectedTag('work');
      expect(controller.notes.map((n) => n.title), ['Work']);

      await controller.mutations.remove(controller.notes.single.id);

      expect(controller.selectedTag, isNull);
      expect(controller.notes.map((n) => n.title), ['Home']);
    });

    test('drops the pending rename undo after the note is deleted', () async {
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.renameTag('work', 'job');
      final id = controller.notes.single.id;

      await controller.mutations.remove(id);
      await controller.mutations.undoRenameTag();

      expect(controller.notes, isEmpty);
      expect(controller.trash.map((n) => n.id), [id]);
    });

    test('addTag adds a standalone tag with zero notes', () async {
      expect(await controller.mutations.addTag('  Idea '), isTrue);

      expect(controller.tagCounts, {'idea': 0});
      expect(controller.filterTagCounts, isEmpty);
      expect(controller.allTags, ['idea']);
      expect(controller.suggestTags('id'), ['idea']);
      expect(await controller.mutations.addTag('idea'), isFalse);
    });

    test('addTag rejects an over-long name', () async {
      expect(
        () =>
            controller.mutations.addTag('a' * (AppConstants.maxTagLength + 1)),
        throwsA(isA<ArgumentError>()),
      );
      expect(controller.tagCounts, isEmpty);
    });

    test('standalone tags persist across controller reloads', () async {
      final settings = SettingsService();
      final first = NotesController(MemoryRepo(), settingsRepository: settings);
      await first.load();
      expect(await first.mutations.addTag('Idea'), isTrue);

      final second =
          NotesController(MemoryRepo(), settingsRepository: settings);
      await second.load();

      expect(second.tagCounts, {'idea': 0});
      expect(second.allTags, ['idea']);
    });

    test('undo rename keeps a tag added after the rename', () async {
      expect(await controller.mutations.addTag('idea'), isTrue);
      expect(await controller.mutations.renameTag('idea', 'concept'), isTrue);
      expect(await controller.mutations.addTag('later'), isTrue);

      await controller.mutations.undoRenameTag();

      expect(controller.tagCounts, {'idea': 0, 'later': 0});
    });

    test('renaming a standalone tag to one already on a note drops the phantom',
        () async {
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['existing'],
      );
      expect(await controller.mutations.addTag('idea'), isTrue);

      expect(await controller.mutations.renameTag('idea', 'existing'), isTrue);
      expect(controller.mutations.standaloneTags, isEmpty);
      expect(controller.tagCounts, {'existing': 1});
    });

    test('renameTag and deleteTag cover standalone tags', () async {
      await controller.mutations.addTag('idea');

      expect(await controller.mutations.renameTag('idea', 'concept'), isTrue);
      expect(controller.tagCounts, {'concept': 0});

      await controller.mutations.undoRenameTag();
      expect(controller.tagCounts, {'idea': 0});

      controller.setSelectedTag('idea');
      await controller.mutations.deleteTag('idea');
      expect(controller.tagCounts, isEmpty);
      expect(controller.selectedTag, isNull);
    });
  });

  group('TagsDialog', () {
    late MockRepository repo;
    late NotesController controller;

    setUp(() async {
      repo = MockRepository();
      controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'One',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Two',
        content: noteContent(),
        tags: ['work', 'home'],
      );
    });

    testWidgets('lists tags with note counts', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();

      expect(find.text('work'), findsOneWidget);
      expect(find.text('home'), findsOneWidget);
      expect(find.text('2 notes'), findsOneWidget);
      expect(find.text('1 note'), findsOneWidget);
    });

    testWidgets('shows an empty state when there are no tags', (tester) async {
      final emptyController = NotesController(MockRepository());
      await emptyController.load();

      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: emptyController))),
      );
      await tester.pump();

      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));
      expect(find.text(l10n.noTags), findsOneWidget);
    });

    testWidgets('adds a new tag from the empty state', (tester) async {
      final emptyController = NotesController(MockRepository());
      await emptyController.load();

      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: emptyController))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      await tester.enterText(find.byType(TextField), ' Idea ');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      await tester.pumpAndSettle();

      expect(find.text(l10n.noTags), findsNothing);
      expect(find.text('idea'), findsOneWidget);
      expect(find.text(l10n.tagNoteCount(0)), findsOneWidget);
      expect(emptyController.tagCounts, {'idea': 0});
    });

    testWidgets('new tag appears in the list', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Idea');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('idea'), findsOneWidget);
      expect(controller.tagCounts, {'work': 2, 'home': 1, 'idea': 0});
    });

    testWidgets('rejects a duplicate tag', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      await tester.enterText(find.byType(TextField), 'WORK');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(find.text(l10n.tagAlreadyExists), findsOneWidget);
      expect(controller.tagCounts, {'work': 2, 'home': 1});
    });

    testWidgets('rejects an over-long tag name', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      await tester.enterText(
        find.byType(TextField),
        'a' * (AppConstants.maxTagLength + 1),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(
        find.text(l10n.tooLong(AppConstants.maxTagLength)),
        findsOneWidget,
      );
      expect(controller.tagCounts, {'work': 2, 'home': 1});
    });

    testWidgets('tapping a tag applies the filter and closes', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();

      await tester.tap(find.text('home'));
      await tester.pumpAndSettle();

      expect(controller.selectedTag, 'home');
      expect(find.byType(TagsDialog), findsNothing);
    });

    testWidgets('tapping the selected tag clears the filter', (tester) async {
      controller.setSelectedTag('home');
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();

      await tester.tap(find.text('home'));
      await tester.pumpAndSettle();

      expect(controller.selectedTag, isNull);
      expect(find.byType(TagsDialog), findsNothing);
    });

    testWidgets('a zero-count standalone tag does not apply a filter',
        (tester) async {
      await controller.mutations.addTag('idea');
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();

      await tester.tap(find.text('idea'));
      await tester.pumpAndSettle();

      expect(controller.selectedTag, isNull);
      expect(find.byType(TagsDialog), findsOneWidget);
    });

    testWidgets('rename merges duplicates and can be undone', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.rename));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, 'office');
      await tester.tap(find.widgetWithText(TextButton, l10n.rename));
      await tester.pumpAndSettle();

      expect(controller.tagCounts, {'office': 2, 'home': 1});
      expect(find.text(l10n.tagRenamed('office')), findsOneWidget);

      await tester.tap(find.text(l10n.undo));
      await tester.pumpAndSettle();

      expect(controller.tagCounts, {'work': 2, 'home': 1});
    });

    testWidgets('rename to an over-long name is rejected with a message',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.rename));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).last,
        'a' * (AppConstants.maxTagLength + 1),
      );
      await tester.tap(find.widgetWithText(TextButton, l10n.rename));
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.tooLong(AppConstants.maxTagLength)),
        findsOneWidget,
      );
      expect(controller.tagCounts, {'work': 2, 'home': 1});
    });

    testWidgets('no-op rename shows no snackbar and keeps the pending undo',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      // A real rename first, then let its snackbar disappear.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.rename));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'office');
      await tester.tap(find.widgetWithText(TextButton, l10n.rename));
      await tester.pumpAndSettle();
      expect(find.text(l10n.tagRenamed('office')), findsOneWidget);
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .clearSnackBars();
      await tester.pumpAndSettle();
      expect(find.text(l10n.tagRenamed('office')), findsNothing);

      // Submitting the prefilled name unchanged is a no-op.
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.rename));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, l10n.rename));
      await tester.pumpAndSettle();

      expect(find.text(l10n.tagRenamed('office')), findsNothing);

      // The pending undo still reverts the first rename, not the no-op.
      await controller.mutations.undoRenameTag();
      await tester.pumpAndSettle();
      expect(controller.tagCounts, {'work': 2, 'home': 1});
    });

    testWidgets('hides an older rename snackbar so undo targets the latest',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      Future<void> renameTag(String tag, String to) async {
        await tester.tap(
          find.descendant(
            of: find.widgetWithText(ListTile, tag),
            matching: find.byIcon(Icons.more_vert),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.rename));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, to);
        await tester.tap(find.widgetWithText(TextButton, l10n.rename));
        await tester.pumpAndSettle();
      }

      // Rename work -> office, then home -> personal while office's snackbar
      // is still on screen.
      await renameTag('work', 'office');
      expect(find.text(l10n.tagRenamed('office')), findsOneWidget);

      await renameTag('home', 'personal');

      // The stale office snackbar is gone, so only the latest can be undone.
      expect(find.text(l10n.tagRenamed('office')), findsNothing);
      expect(find.text(l10n.tagRenamed('personal')), findsOneWidget);

      await tester.tap(find.text(l10n.undo));
      await tester.pumpAndSettle();

      // Only the personal rename is reverted; office is left untouched.
      expect(controller.tagCounts, {'office': 2, 'home': 1});
    });

    testWidgets('delete removes the tag from every note', (tester) async {
      await tester.pumpWidget(
        buildTestApp(_dialogHost(TagsDialog(controller: controller))),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(tester.element(find.byType(TagsDialog)));

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, l10n.delete));
      await tester.pumpAndSettle();

      expect(controller.tagCounts, {'home': 1});
      expect(repo.notes.every((n) => !n.tags.contains('work')), isTrue);
    });
  });

  group('Tag filtering in the UI', () {
    testWidgets('home chip row filters by tag', (tester) async {
      final repo = MockRepository();
      final controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Work note',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Home note',
        content: noteContent(),
        tags: ['home'],
      );

      await tester.pumpWidget(buildTestApp(_buildHome(controller)));
      await tester.pump();

      expect(find.text('Work note'), findsOneWidget);
      await tester.tap(find.text('work (1)'));
      await tester.pump();

      expect(controller.selectedTag, 'work');
      expect(find.text('Work note'), findsOneWidget);
      expect(find.text('Home note'), findsNothing);
    });

    testWidgets('home hides the tag filter row when the setting is off',
        (tester) async {
      final repo = MockRepository();
      final controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Work note',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.setShowTagFilter(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller)));
      await tester.pump();

      expect(find.text('work (1)'), findsNothing);

      await controller.setShowTagFilter(true);
      await tester.pump();
      expect(find.text('work (1)'), findsOneWidget);
    });

    testWidgets('standalone tag with zero notes is not a home filter chip',
        (tester) async {
      final repo = MockRepository();
      final controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Work note',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addTag('idea');

      await tester.pumpWidget(buildTestApp(_buildHome(controller)));
      await tester.pump();

      expect(find.text('work (1)'), findsOneWidget);
      expect(find.text('idea (0)'), findsNothing);
    });

    testWidgets('home app bar opens the tag manager', (tester) async {
      final repo = MockRepository();
      final controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Note',
        content: noteContent(),
        tags: ['work'],
      );

      await tester.pumpWidget(buildTestApp(_buildHome(controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(TagsDialog), findsOneWidget);
      expect(find.text('1 note'), findsOneWidget);
    });

    testWidgets('note dialog lists a standalone tag added in the manager',
        (tester) async {
      final repo = MockRepository();
      final controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Existing',
        content: noteContent(),
        tags: ['work'],
      );
      expect(await controller.mutations.addTag('idea'), isTrue);

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(controller: controller, showToolbar: false),
        ),
      );

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ActionChip, 'idea'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'work'), findsOneWidget);

      await tester.tap(find.widgetWithText(ActionChip, 'idea'));
      await tester.pump();
      expect(find.widgetWithText(Chip, 'idea'), findsOneWidget);
    });

    testWidgets('note dialog suggests existing tags after two characters',
        (tester) async {
      final repo = MockRepository();
      final controller = NotesController(repo);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Existing',
        content: noteContent(),
        tags: ['work'],
      );

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(controller: controller, showToolbar: false),
        ),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pumpAndSettle();

      final field = find.widgetWithText(TextField, l10n.newTag);
      await tester.enterText(field, 'w');
      await tester.pump();
      expect(find.widgetWithText(ActionChip, 'work'), findsNothing);

      await tester.enterText(field, 'wo');
      await tester.pump();
      expect(find.widgetWithText(ActionChip, 'work'), findsOneWidget);

      await tester.tap(find.widgetWithText(ActionChip, 'work'));
      await tester.pump();
      expect(find.widgetWithText(Chip, 'work'), findsOneWidget);
    });
  });
}
