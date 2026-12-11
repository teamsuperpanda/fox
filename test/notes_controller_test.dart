import 'dart:async';

import 'package:characters/characters.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/search_filters.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';

import 'test_helpers.dart';

class _FailingSettingsService extends SettingsService {
  @override
  Future<void> save(Settings settings) =>
      Future.error(StateError('write failed'));
}

class _FailingDeleteRepo extends MemoryRepo {
  bool failWrites = false;

  @override
  Future<void> upsert(Note note) {
    if (failWrites) return Future.error(StateError('write failed'));
    return super.upsert(note);
  }
}

class _FailingFolderNoteUpdateRepo extends MemoryRepo {
  bool deleteFolderCalled = false;

  @override
  Future<void> upsertAll(List<Note> notes) =>
      Future.error(StateError('note update failed'));

  @override
  Future<void> deleteFolder(String id) async {
    deleteFolderCalled = true;
  }
}

class _FailingFolderDeleteRepo extends MemoryRepo {
  @override
  Future<void> deleteFolder(String id) =>
      Future.error(StateError('folder delete failed'));
}

class _BlockingUpsertRepo extends MemoryRepo {
  bool blockNextUpsert = false;
  final upsertStarted = Completer<void>();
  final resumeUpsert = Completer<void>();

  @override
  Future<void> upsert(Note note) async {
    if (blockNextUpsert) {
      blockNextUpsert = false;
      upsertStarted.complete();
      await resumeUpsert.future;
    }
    await super.upsert(note);
  }
}

void main() {
  group('NotesController', () {
    late MemoryRepo repo;
    late NotesController controller;

    setUp(() {
      repo = MemoryRepo();
      controller = NotesController(repo);
    });

    test('initial load -> empty list', () async {
      expect(controller.loading, isFalse);
      await controller.load();
      expect(controller.loading, isFalse);
      expect(controller.notes, isEmpty);
    });

    test('add note -> appears in list', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
          title: 'A',
          content: contentOf(Document.fromJson([
            {'insert': 'content\n'}
          ])));
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'A');
      expect(controller.notes.first.pinned, isFalse);
    });

    test('update note keeps id and changes fields', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
          title: 'A',
          content: contentOf(Document.fromJson([
            {'insert': 'different content\n'}
          ])));
      final first = controller.notes.first;
      await controller.mutations.addOrUpdate(
        id: first.id,
        title: 'B',
        content: contentOf(Document.fromJson([
          {'insert': 'c2\n'}
        ])),
        pinned: true,
      );
      final updated = controller.notes.firstWhere((n) => n.id == first.id);
      expect(updated.title, 'B');
      expect(updated.plainText, 'c2\n');
      expect(updated.pinned, isTrue);
    });

    test('pinning sorts pinned first', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'N1', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'N2', content: noteContent());
      final n1 = controller.notes.firstWhere((n) => n.title == 'N1');
      await controller.mutations.setPinned(n1.id, true);
      expect(controller.notes.first.title, 'N1'); // pinned to top
    });

    test('newest non-pinned appears before older', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Old', content: noteContent());
      // Ensure a different updatedAt
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await controller.mutations
          .addOrUpdate(title: 'New', content: noteContent());
      final titles = controller.notes.map((e) => e.title).toList();
      expect(titles, ['New', 'Old']);
    });

    test('remove deletes note', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'ToDelete', content: noteContent());
      final id = controller.notes.first.id;
      await controller.mutations.remove(id);
      expect(controller.notes.any((n) => n.id == id), isFalse);
    });

    test('failed remove preserves the previous undo target', () async {
      final failingRepo = _FailingDeleteRepo();
      final failingController = NotesController(failingRepo);
      await failingController.load();
      await failingController.mutations.addOrUpdate(
        title: 'First',
        content: noteContent(),
      );
      await failingController.mutations.addOrUpdate(
        title: 'Second',
        content: noteContent(),
      );
      final first = failingController.notes.firstWhere(
        (note) => note.title == 'First',
      );
      final second = failingController.notes.firstWhere(
        (note) => note.title == 'Second',
      );

      await failingController.mutations.remove(first.id);
      failingRepo.failWrites = true;

      await expectLater(
        failingController.mutations.remove(second.id),
        throwsA(isA<StateError>()),
      );
      expect(failingController.lastRemovedNote?.id, first.id);
      expect(failingController.find(second.id), same(second));
    });

    test('find returns note or null', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'A', content: noteContent());
      final id = controller.notes.first.id;
      expect(controller.find(id)?.title, 'A');
      expect(controller.find('missing'), isNull);
    });

    test('find returns note even when search term filters it from view',
        () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Alpha', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Beta', content: noteContent());

      final alphaId = controller.notes.firstWhere((n) => n.title == 'Alpha').id;

      controller.setSearchTerm('Beta');
      // find() searches _allNotes, so Alpha is still found even though
      // it's filtered out of the visible notes list.
      expect(controller.find(alphaId)?.title, 'Alpha');

      controller.setSearchTerm('');
      expect(controller.find(alphaId)?.title, 'Alpha');
    });

    test('search filters notes by title and content', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
          title: 'Apple',
          content: contentOf(Document.fromJson([
            {'insert': 'fruit\n'}
          ])));
      await controller.mutations.addOrUpdate(
          title: 'Banana',
          content: contentOf(Document.fromJson([
            {'insert': 'yellow\n'}
          ])));
      await controller.mutations.addOrUpdate(
          title: 'Car',
          content: contentOf(Document.fromJson([
            {'insert': 'vehicle\n'}
          ])));

      controller.setSearchTerm('a');
      expect(controller.notes.length, 3); // Apple, Banana, Car all contain 'a'
      expect(controller.notes.map((n) => n.title),
          ['Apple', 'Car', 'Banana']); // ranked: title prefix first

      controller.setSearchTerm('fruit');
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'Apple');

      controller.setSearchTerm('');
      expect(controller.notes.length, 3);
    });

    test('search matches raw content of unparseable notes', () async {
      await controller.load();
      await repo.upsert(
        makeNote(
          id: 'broken',
          title: 'Garbled',
          content: '{"ops":[{"insert":"needle in raw text"',
        ),
      );
      await controller.load();

      expect(controller.brokenNotes, hasLength(1));

      controller.setSearchTerm('needle');
      expect(controller.notes, hasLength(1));
      expect(controller.notes.single.title, 'Garbled');

      controller.setSearchTerm('');
    });

    test('addOrUpdate refuses to overwrite unparseable content', () async {
      await controller.load();
      await repo.upsert(
        makeNote(id: 'broken', title: 'Garbled', content: '{"broken":'),
      );
      await controller.load();

      await expectLater(
        controller.mutations.addOrUpdate(
          id: 'broken',
          title: 'Garbled',
          content: noteContent(),
        ),
        throwsStateError,
      );

      final stored = await repo.getAll();
      expect(stored.single.content, '{"broken":');
    });

    test('search filters notes by tags', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
          title: 'Note 1', content: noteContent(), tags: ['work', 'important']);
      await controller.mutations.addOrUpdate(
          title: 'Note 2', content: noteContent(), tags: ['personal']);
      await controller.mutations
          .addOrUpdate(title: 'Note 3', content: noteContent());

      controller.setSearchTerm('work');
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'Note 1');

      controller.setSearchTerm('personal');
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'Note 2');

      controller.setSearchTerm('Note');
      expect(controller.notes.length, 3);
    });

    test('search is diacritic insensitive', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Café', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Tea', content: noteContent());

      controller.setSearchTerm('cafe');
      expect(controller.notes.map((n) => n.title), ['Café']);

      controller.setSearchTerm('CAFÉ');
      expect(controller.notes.map((n) => n.title), ['Café']);
    });

    test('search requires every word in any order', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Tax return',
        content: contentOf(Document.fromJson([
          {'insert': 'filing for 2025\n'}
        ])),
      );
      await controller.mutations.addOrUpdate(
        title: 'Tax notes',
        content: contentOf(Document.fromJson([
          {'insert': 'no year here\n'}
        ])),
      );

      controller.setSearchTerm('tax 2025');
      expect(controller.notes.map((n) => n.title), ['Tax return']);

      controller.setSearchTerm('2025 tax');
      expect(controller.notes.map((n) => n.title), ['Tax return']);
    });

    test('search tolerates a single typo in longer words', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Shopping',
        content: contentOf(Document.fromJson([
          {'insert': 'keep the receipt\n'}
        ])),
      );

      controller.setSearchTerm('reciept');
      expect(controller.notes.map((n) => n.title), ['Shopping']);
    });

    test('search ranks title, then tag, then body matches', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Other',
        content: contentOf(Document.fromJson([
          {'insert': 'apple\n'}
        ])),
      );
      await controller.mutations.addOrUpdate(
        title: 'Shopping list',
        content: noteContent(),
        tags: ['apple'],
      );
      await controller.mutations
          .addOrUpdate(title: 'Apple pie', content: noteContent());

      controller.setSearchTerm('apple');
      expect(
        controller.notes.map((n) => n.title),
        ['Apple pie', 'Shopping list', 'Other'],
      );
    });

    test('search ranks title prefixes above title substrings', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Pineapple', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Apple', content: noteContent());

      controller.setSearchTerm('apple');
      expect(controller.notes.map((n) => n.title), ['Apple', 'Pineapple']);
    });

    test('sort by title ascending', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Zebra', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Apple', content: noteContent());
      await controller.setSortBy(SortBy.titleAsc);
      expect(controller.notes.map((n) => n.title), ['Apple', 'Zebra']);
    });

    test('sort by title descending', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Apple', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Zebra', content: noteContent());
      await controller.setSortBy(SortBy.titleDesc);
      expect(controller.notes.map((n) => n.title), ['Zebra', 'Apple']);
    });

    test('title sort ignores case', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Zebra', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'apple', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Banana', content: noteContent());

      await controller.setSortBy(SortBy.titleAsc);
      expect(
          controller.notes.map((n) => n.title), ['apple', 'Banana', 'Zebra']);

      await controller.setSortBy(SortBy.titleDesc);
      expect(
          controller.notes.map((n) => n.title), ['Zebra', 'Banana', 'apple']);
    });

    test('title sort folds accents onto their base letter', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Zebra', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Éclair', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'apple', content: noteContent());

      await controller.setSortBy(SortBy.titleAsc);
      expect(
          controller.notes.map((n) => n.title), ['apple', 'Éclair', 'Zebra']);
    });

    test('equal titles sort deterministically', () async {
      await controller.load();
      for (var i = 0; i < 4; i++) {
        await controller.mutations
            .addOrUpdate(title: 'Same', content: noteContent());
      }
      await controller.setSortBy(SortBy.titleAsc);
      final first = controller.notes.map((n) => n.id).toList();
      await controller.setSortBy(SortBy.dateAsc);
      await controller.setSortBy(SortBy.titleAsc);
      expect(controller.notes.map((n) => n.id), first);
    });

    test('sort by date ascending', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Old', content: noteContent());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await controller.mutations
          .addOrUpdate(title: 'New', content: noteContent());
      await controller.setSortBy(SortBy.dateAsc);
      expect(controller.notes.map((n) => n.title), ['Old', 'New']);
    });

    test('loading state is managed correctly', () async {
      expect(controller.loading, isFalse);

      // Start loading
      final loadFuture = controller.load();
      expect(controller.loading, isTrue);

      await loadFuture;
      expect(controller.loading, isFalse);
    });

    test('addOrUpdate rejects note with empty title and content', () async {
      await controller.load();
      expect(
          () => controller.mutations
              .addOrUpdate(title: '', content: noteContent()),
          throwsA(isA<ArgumentError>()));
    });

    test('addOrUpdate allows note with title only', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Title Only', content: noteContent());
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'Title Only');
    });

    // --- Undo remove ---

    test('undoRemove restores the last deleted note', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Restore Me', content: noteContent());
      final id = controller.notes.first.id;

      await controller.mutations.remove(id);
      expect(controller.notes, isEmpty);
      expect(controller.lastRemovedNote, isNotNull);

      await controller.mutations.undoRemove();
      expect(controller.notes.length, 1);
      expect(controller.notes.first.id, id);
      expect(controller.lastRemovedNote, isNull);
    });

    test('undoRemove does nothing when no note was removed', () async {
      await controller.load();
      await controller.mutations.undoRemove();
      expect(controller.notes, isEmpty);
    });

    test('undo survives an unrelated pin', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Doomed', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Other', content: noteContent());
      final doomed = controller.notes.firstWhere((n) => n.title == 'Doomed');
      final other = controller.notes.firstWhere((n) => n.title == 'Other');

      await controller.mutations.remove(doomed.id);
      await controller.mutations.setPinned(other.id, true);

      expect(controller.lastRemovedNote?.id, doomed.id);
      await controller.mutations.undoRemove();
      expect(controller.find(doomed.id), isNotNull);
    });

    test('undo survives an unrelated edit', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Doomed', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Other', content: noteContent());
      final doomed = controller.notes.firstWhere((n) => n.title == 'Doomed');
      final other = controller.notes.firstWhere((n) => n.title == 'Other');

      await controller.mutations.remove(doomed.id);
      await controller.mutations.addOrUpdate(
        id: other.id,
        title: 'Other edited',
        content: noteContent(),
      );

      await controller.mutations.undoRemove();
      expect(controller.find(doomed.id), isNotNull);
    });

    test('undo twice restores both deleted notes in order', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'First', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Second', content: noteContent());
      final first = controller.notes.firstWhere((n) => n.title == 'First');
      final second = controller.notes.firstWhere((n) => n.title == 'Second');

      await controller.mutations.remove(first.id);
      await controller.mutations.remove(second.id);
      expect(controller.notes, isEmpty);

      await controller.mutations.undoRemove();
      expect(controller.notes.single.id, second.id);
      expect(controller.lastRemovedNote?.id, first.id);

      await controller.mutations.undoRemove();
      expect(controller.notes.map((n) => n.id).toSet(), {first.id, second.id});
      expect(controller.lastRemovedNote, isNull);
    });

    test('undoRemove restores a note as unfiled when its folder is gone',
        () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Temp');
      final folderId = controller.folders.single.id;
      await controller.mutations.addOrUpdate(
        title: 'Filed',
        content: noteContent(),
        folderId: folderId,
      );
      final noteId = controller.notes.single.id;

      await controller.mutations.remove(noteId);
      await controller.mutations.folderWrites.deleteFolder(folderId);
      expect(controller.folders, isEmpty);

      await controller.mutations.undoRemove();
      final restored = controller.find(noteId);
      expect(restored, isNotNull);
      expect(restored!.folderId, isNull);

      await controller.setSelectedFolder(AppConstants.unfiledFolderId);
      expect(controller.notes.map((n) => n.id), [noteId]);
    });

    test('undoRemove does not clear a newer concurrent undo target', () async {
      final blockingRepo = _BlockingUpsertRepo();
      final blockingController = NotesController(blockingRepo);
      await blockingController.load();
      await blockingController.mutations.addOrUpdate(
        title: 'First',
        content: noteContent(),
      );
      await blockingController.mutations.addOrUpdate(
        title: 'Second',
        content: noteContent(),
      );
      final first = blockingController.notes.firstWhere(
        (note) => note.title == 'First',
      );
      final second = blockingController.notes.firstWhere(
        (note) => note.title == 'Second',
      );
      await blockingController.mutations.remove(first.id);
      blockingRepo.blockNextUpsert = true;

      final undoFuture = blockingController.mutations.undoRemove();
      await blockingRepo.upsertStarted.future;
      await blockingController.mutations.remove(second.id);
      blockingRepo.resumeUpsert.complete();
      await undoFuture;

      expect(blockingController.find(first.id)?.id, first.id);
      expect(blockingController.find(second.id), isNull);
      expect(blockingController.lastRemovedNote?.id, second.id);
    });

    // --- hasNotes ---

    test('hasNotes is false when empty', () async {
      await controller.load();
      expect(controller.hasNotes, isFalse);
    });

    test('hasNotes is true even when search hides all notes', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Hidden', content: noteContent());
      controller.setSearchTerm('zzzzz');
      expect(controller.notes, isEmpty);
      expect(controller.hasNotes, isTrue);
    });

    test('an archived note is hidden from the list and from search', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Archived note', content: noteContent());
      final id = controller.notes.single.id;

      await controller.mutations.archiveWrites.archive(id);

      expect(controller.notes, isEmpty);
      expect(controller.archivedNotes.single.id, id);

      controller.setSearchTerm('archived');
      expect(controller.notes, isEmpty);
      controller.setSearchTerm('');
    });

    test('includeArchived shows archived notes in the list and search',
        () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Archived note', content: noteContent());
      final id = controller.notes.single.id;
      await controller.mutations.archiveWrites.archive(id);

      await controller.setIncludeArchived(true);

      expect(controller.notes.single.id, id);
      controller.setSearchTerm('archived');
      expect(controller.notes.single.id, id);
      controller.setSearchTerm('');
    });

    test('hasNotes is true when only archived notes exist', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Archived', content: noteContent());
      await controller.mutations.archiveWrites
          .archive(controller.notes.single.id);

      expect(controller.notes, isEmpty);
      expect(controller.hasNotes, isTrue);
    });

    // --- View option setters ---

    test('setShowTags notifies listeners', () async {
      await controller.load();
      var count = 0;
      controller.addListener(() => count++);
      await controller.setShowTags(false);
      expect(controller.showTags, isFalse);
      expect(count, 1);
    });

    test('setShowContent notifies listeners', () async {
      await controller.load();
      var count = 0;
      controller.addListener(() => count++);
      await controller.setShowContent(false);
      expect(controller.showContent, isFalse);
      expect(count, 1);
    });

    test('setAlternatingColors notifies listeners', () async {
      await controller.load();
      var count = 0;
      controller.addListener(() => count++);
      await controller.setAlternatingColors(true);
      expect(controller.alternatingColors, isTrue);
      expect(count, 1);
    });

    test('setFabAnimation notifies listeners', () async {
      await controller.load();
      var count = 0;
      controller.addListener(() => count++);
      await controller.setFabAnimation(false);
      expect(controller.fabAnimation, isFalse);
      expect(count, 1);
    });

    test('setHapticsEnabled false is persisted and re-read', () async {
      final settings = SettingsService();
      final controller = NotesController(
        MockRepository(),
        settingsRepository: settings,
      );
      await controller.load();

      await controller.setHapticsEnabled(false);

      expect(controller.hapticsEnabled, isFalse);
      expect(settings.settings.hapticsEnabled, isFalse);
    });

    test('reads preferences from the settings service', () async {
      final settings = SettingsService();
      await settings.setSortBy('titleAsc');
      await settings.setShowTags(false);
      final controller = NotesController(
        MockRepository(),
        settingsRepository: settings,
      );

      expect(controller.sortBy, SortBy.titleAsc);
      expect(controller.showTags, isFalse);
    });

    test('failed preference write surfaces and keeps the old value', () async {
      final controller = NotesController(
        MockRepository(),
        settingsRepository: _FailingSettingsService(),
      );
      await controller.load();

      await expectLater(
        controller.setShowTags(false),
        throwsA(isA<StateError>()),
      );
      expect(controller.showTags, isTrue);
    });

    test('failed sort write rolls back the view order', () async {
      final controller = NotesController(
        MockRepository(),
        settingsRepository: _FailingSettingsService(),
      );
      await controller.load();

      await expectLater(
        controller.setSortBy(SortBy.titleAsc),
        throwsA(isA<StateError>()),
      );
      expect(controller.sortBy, SortBy.dateDesc);
    });

    test('failed folder filter write rolls back the filter', () async {
      final controller = NotesController(
        MockRepository(),
        settingsRepository: _FailingSettingsService(),
      );
      await controller.load();

      await expectLater(
        controller.setSelectedFolder(AppConstants.unfiledFolderId),
        throwsA(isA<StateError>()),
      );
      expect(controller.selectedFolderId, isNull);
    });

    // --- Folder CRUD ---

    test('addFolder creates a folder', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      expect(controller.folders.length, 1);
      expect(controller.folders.first.name, 'Work');
    });

    test('renameFolder updates the folder name', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Old Name');
      final id = controller.folders.first.id;
      await controller.mutations.folderWrites.renameFolder(id, 'New Name');
      expect(controller.folders.first.name, 'New Name');
    });

    test('deleteFolder removes folder and clears notes folderId', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('ToDelete');
      final folderId = controller.folders.first.id;

      await controller.mutations.addOrUpdate(
        title: 'In Folder',
        content: noteContent(),
        folderId: folderId,
      );
      expect(controller.notes.first.folderId, folderId);

      await controller.mutations.folderWrites.deleteFolder(folderId);
      expect(controller.folders, isEmpty);
      expect(controller.notes.first.folderId, isNull);
    });

    test('deleteFolder moves the filter to Unfiled when deleting it', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Active');
      final folderId = controller.folders.first.id;
      await controller.setSelectedFolder(folderId);
      expect(controller.selectedFolderId, folderId);

      await controller.mutations.folderWrites.deleteFolder(folderId);
      expect(controller.selectedFolderId, AppConstants.unfiledFolderId);
    });

    test('deleteFolder updates the view when the settings write fails',
        () async {
      final failingController = NotesController(
        MemoryRepo(),
        settingsRepository: _FailingSettingsService(),
      );
      await failingController.load();
      await failingController.mutations.folderWrites.addFolder('Doomed');
      final folderId = failingController.folders.single.id;
      await failingController.mutations.addOrUpdate(
        title: 'Filed',
        content: noteContent(),
        folderId: folderId,
      );

      await failingController.mutations.folderWrites.deleteFolder(folderId);

      expect(failingController.folders, isEmpty);
      expect(failingController.notes.single.folderId, isNull);
    });

    test('deleteFolder keeps note timestamps', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Keep Date');
      final folderId = controller.folders.first.id;
      await controller.mutations.addOrUpdate(
        title: 'Filed note',
        content: noteContent(),
        folderId: folderId,
      );
      final before = controller.notes.single.updatedAt;

      await controller.mutations.folderWrites.deleteFolder(folderId);

      final after = controller.notes.single.updatedAt;
      expect(after, before);
      expect(controller.notes.single.folderId, isNull);
    });

    test('undoDeleteFolder restores the folder and its memberships', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Undo Me');
      final folderId = controller.folders.first.id;
      await controller.mutations.addOrUpdate(
        title: 'Filed',
        content: noteContent(),
        folderId: folderId,
      );
      await controller.mutations
          .addOrUpdate(title: 'Unfiled', content: noteContent());

      await controller.mutations.folderWrites.deleteFolder(folderId);
      expect(controller.folders, isEmpty);
      expect(controller.lastDeletedFolder?.id, folderId);

      await controller.mutations.folderWrites.undoDeleteFolder();

      expect(controller.folders.single.id, folderId);
      expect(controller.find(controller.notes.first.id), isNotNull);
      final filed = controller.find(
        controller.notes.firstWhere((n) => n.title == 'Filed').id,
      );
      expect(filed?.folderId, folderId);
      final loose = controller.find(
        controller.notes.firstWhere((n) => n.title == 'Unfiled').id,
      );
      expect(loose?.folderId, isNull);
      expect(controller.lastDeletedFolder, isNull);
    });

    test('deleteFolder keeps folder when clearing note references fails',
        () async {
      final failingRepo = _FailingFolderNoteUpdateRepo();
      final failingController = NotesController(failingRepo);
      await failingController.load();
      await failingController.mutations.folderWrites.addFolder('Still present');
      final folderId = failingController.folders.single.id;
      await failingController.mutations.addOrUpdate(
        title: 'Filed note',
        content: noteContent(),
        folderId: folderId,
      );
      await failingController.setSelectedFolder(folderId);

      await expectLater(
        failingController.mutations.folderWrites.deleteFolder(folderId),
        throwsA(isA<StateError>()),
      );

      expect(failingRepo.deleteFolderCalled, isFalse);
      expect(failingController.folders.single.id, folderId);
      expect(failingController.selectedFolderId, folderId);
      expect(
        failingController.find(failingController.notes.single.id)?.folderId,
        folderId,
      );
    });

    // --- Length limits ---

    test('addOrUpdate rejects a title over the limit', () async {
      await controller.load();
      await expectLater(
        controller.mutations.addOrUpdate(
          title: 'a' * (AppConstants.maxTitleLength + 1),
          content: noteContent(),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(controller.notes, isEmpty);
    });

    test('addOrUpdate accepts a title at the limit', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'a' * AppConstants.maxTitleLength,
        content: noteContent(),
      );
      expect(controller.notes.single.title.characters.length,
          AppConstants.maxTitleLength);
    });

    test('title limit counts graphemes, so emoji count as one', () async {
      await controller.load();
      // A family emoji is one grapheme but many code units.
      const emoji = '👨‍👩‍👧‍👦';
      await controller.mutations.addOrUpdate(
        title: emoji * AppConstants.maxTitleLength,
        content: noteContent(),
      );
      expect(controller.notes.single.title.characters.length,
          AppConstants.maxTitleLength);
    });

    test('addFolder rejects a name over the limit', () async {
      await controller.load();
      await expectLater(
        controller.mutations.folderWrites
            .addFolder('a' * (AppConstants.maxFolderNameLength + 1)),
        throwsA(isA<ArgumentError>()),
      );
      expect(controller.folders, isEmpty);
    });

    test('renameFolder rejects a name over the limit', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final id = controller.folders.single.id;
      await expectLater(
        controller.mutations.folderWrites
            .renameFolder(id, 'a' * (AppConstants.maxFolderNameLength + 1)),
        throwsA(isA<ArgumentError>()),
      );
      expect(controller.folders.single.name, 'Work');
    });

    test('addOrUpdate rejects a tag over the limit', () async {
      await controller.load();
      await expectLater(
        controller.mutations.addOrUpdate(
          title: 'Tagged',
          content: noteContent(),
          tags: ['a' * (AppConstants.maxTagLength + 1)],
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(controller.notes, isEmpty);
    });

    test('addOrUpdate keeps a pre-existing over-limit tag', () async {
      final longTag = 'a' * (AppConstants.maxTagLength + 5);
      final legacy = makeNote(id: 'legacy', title: 'Old', tags: [longTag]);
      await repo.upsert(legacy);
      await controller.load();

      await controller.mutations.addOrUpdate(
        id: 'legacy',
        title: 'Edited',
        content: noteContent(),
        tags: [longTag],
      );

      expect(controller.notes.single.title, 'Edited');
      expect(controller.notes.single.tags, contains(longTag));
    });

    test('deleteFolder rolls back note writes when the folder delete fails',
        () async {
      final failingRepo = _FailingFolderDeleteRepo();
      final failingController = NotesController(failingRepo);
      await failingController.load();
      await failingController.mutations.folderWrites.addFolder('Doomed');
      final folderId = failingController.folders.single.id;
      await failingController.mutations.addOrUpdate(
        title: 'Filed note',
        content: noteContent(),
        folderId: folderId,
      );

      await expectLater(
        failingController.mutations.folderWrites.deleteFolder(folderId),
        throwsA(isA<StateError>()),
      );

      expect(failingController.folders.single.id, folderId);
      expect(failingController.notes.single.folderId, folderId);
      expect(failingRepo.getAll().then((n) => n.single.folderId),
          completion(folderId));
    });

    // --- Folder filter ---
    test('setSelectedFolder filters notes by folder', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('A');
      final folderId = controller.folders.first.id;

      await controller.mutations.addOrUpdate(
          title: 'InFolder', content: noteContent(), folderId: folderId);
      await controller.mutations
          .addOrUpdate(title: 'NoFolder', content: noteContent());

      await controller.setSelectedFolder(folderId);
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'InFolder');

      await controller.setSelectedFolder(null);
      expect(controller.notes.length, 2);
    });

    test('unfiled filter shows only notes without a folder', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('F');
      final folderId = controller.folders.first.id;

      await controller.mutations.addOrUpdate(
          title: 'Filed', content: noteContent(), folderId: folderId);
      await controller.mutations
          .addOrUpdate(title: 'Unfiled', content: noteContent());

      await controller.setSelectedFolder(AppConstants.unfiledFolderId);
      expect(controller.notes.length, 1);
      expect(controller.notes.first.title, 'Unfiled');
    });

    test('search with a folder selected sees notes from other folders',
        () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final folderId = controller.folders.single.id;
      await controller.mutations.addOrUpdate(
        title: 'Folder budget',
        content: noteContent(),
        folderId: folderId,
      );
      await controller.mutations
          .addOrUpdate(title: 'Other budget', content: noteContent());

      await controller.setSelectedFolder(folderId);
      expect(controller.notes.map((n) => n.title), ['Folder budget']);

      controller.setSearchTerm('budget');
      expect(
        controller.notes.map((n) => n.title),
        ['Other budget', 'Folder budget'],
      );
    });

    test('folder scope keeps the search inside the selected folder', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final folderId = controller.folders.single.id;
      await controller.mutations.addOrUpdate(
        title: 'Folder budget',
        content: noteContent(),
        folderId: folderId,
      );
      await controller.mutations
          .addOrUpdate(title: 'Other budget', content: noteContent());

      await controller.setSelectedFolder(folderId);
      controller.setSearchScope(SearchScope.folder);
      controller.setSearchTerm('budget');

      expect(controller.notes.map((n) => n.title), ['Folder budget']);
    });

    test('search scope persists through the settings service', () async {
      final settings = SettingsService();
      final first = NotesController(MemoryRepo(), settingsRepository: settings);
      await first.load();
      first.setSearchScope(SearchScope.folder);
      await Future<void>.delayed(Duration.zero);

      final second =
          NotesController(MemoryRepo(), settingsRepository: settings);
      await second.load();
      expect(second.searchScope, SearchScope.folder);
    });

    test('pinned filter narrows results', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Pinned', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Loose', content: noteContent());
      final pinned = controller.notes.firstWhere((n) => n.title == 'Pinned');
      await controller.mutations.setPinned(pinned.id, true);

      controller.setFilters(const SearchFilters(pinnedOnly: true));
      expect(controller.notes.map((n) => n.title), ['Pinned']);
    });

    test('tag filter is case insensitive', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['Work'],
      );
      await controller.mutations
          .addOrUpdate(title: 'Untagged', content: noteContent());

      controller.setFilters(const SearchFilters(tag: 'work'));
      expect(controller.notes.map((n) => n.title), ['Tagged']);
    });

    test('colour filter narrows results', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Red',
        content: noteContent(),
        color: '#FF5252',
      );
      await controller.mutations
          .addOrUpdate(title: 'Plain', content: noteContent());

      controller.setFilters(const SearchFilters(color: '#FF5252'));
      expect(controller.notes.map((n) => n.title), ['Red']);
    });

    test('date range filter uses the last updated date', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Recent', content: noteContent());
      final now = DateTime.now();

      controller.setFilters(
        SearchFilters(
          from: now.subtract(const Duration(minutes: 1)),
          to: now.add(const Duration(minutes: 1)),
        ),
      );
      expect(controller.notes.map((n) => n.title), ['Recent']);

      controller.setFilters(
        SearchFilters(
          from: now.subtract(const Duration(days: 2)),
          to: now.subtract(const Duration(days: 1)),
        ),
      );
      expect(controller.notes, isEmpty);
    });

    test('a picked day range includes the end of its last day', () async {
      await repo.upsert(
        makeNote(
          id: 'late',
          title: 'Late',
          updatedAt: DateTime(2024, 2, 9, 23, 59, 59, 999),
        ),
      );
      await repo.upsert(
        makeNote(
          id: 'next-day',
          title: 'Next day',
          updatedAt: DateTime(2024, 2, 10),
        ),
      );
      await repo.upsert(
        makeNote(
          id: 'before',
          title: 'Before',
          updatedAt: DateTime(2024, 1, 4, 23, 59, 59, 999),
        ),
      );
      await controller.load();

      controller.setFilters(
        SearchFilters.dayRange(DateTime(2024, 1, 5), DateTime(2024, 2, 9)),
      );

      expect(controller.notes.map((n) => n.title), ['Late']);
    });

    test('an empty colour filter keeps only the notes with no colour',
        () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Red',
        content: noteContent(),
        color: '#FF5252',
      );
      await controller.mutations
          .addOrUpdate(title: 'Plain', content: noteContent());

      controller.setFilters(const SearchFilters(color: ''));

      expect(controller.notes.map((n) => n.title), ['Plain']);
    });

    test('combining two filters narrows correctly', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Pinned work',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Loose work',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Pinned home',
        content: noteContent(),
        tags: ['home'],
      );
      final pinned =
          controller.notes.firstWhere((n) => n.title == 'Pinned work');
      await controller.mutations.setPinned(pinned.id, true);
      final pinnedHome =
          controller.notes.firstWhere((n) => n.title == 'Pinned home');
      await controller.mutations.setPinned(pinnedHome.id, true);

      controller.setFilters(
        const SearchFilters(tag: 'work', pinnedOnly: true),
      );
      expect(controller.notes.map((n) => n.title), ['Pinned work']);
    });

    test('filters apply while searching and clearFilters restores the list',
        () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Project plan',
        content: noteContent(),
        tags: ['work'],
      );
      await controller.mutations.addOrUpdate(
        title: 'Project notes',
        content: noteContent(),
        tags: ['home'],
      );

      controller.setSearchTerm('project');
      expect(controller.notes, hasLength(2));

      controller.setFilters(const SearchFilters(tag: 'home'));
      expect(controller.notes.map((n) => n.title), ['Project notes']);

      controller.clearFilters();
      expect(controller.notes, hasLength(2));
    });

    test('allTags lists unique tags sorted', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'A',
        content: noteContent(),
        tags: ['work', 'Home'],
      );
      await controller.mutations.addOrUpdate(
        title: 'B',
        content: noteContent(),
        tags: ['work', 'zebra'],
      );

      expect(controller.allTags, ['work', 'Home', 'zebra']);
    });

    // --- folderNameExists ---

    test('folderNameExists is case-insensitive and ignores whitespace',
        () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      expect(controller.folderNameExists('Work'), isTrue);
      expect(controller.folderNameExists(' work '), isTrue);
      expect(controller.folderNameExists('Work '), isTrue);
      expect(controller.folderNameExists('Play'), isFalse);
    });

    test('folderNameExists ignores the folder being renamed', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final id = controller.folders.single.id;
      expect(controller.folderNameExists('Work', exceptId: id), isFalse);
    });

    // --- getFolderName ---

    test('getFolderName returns name for valid id', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Named');
      final id = controller.folders.first.id;
      expect(controller.getFolderName(id), 'Named');
    });

    test('getFolderName returns null for unknown id', () async {
      await controller.load();
      expect(controller.getFolderName('non-existent'), isNull);
    });

    test('getFolderName returns null for null id', () async {
      await controller.load();
      expect(controller.getFolderName(null), isNull);
    });

    // --- addOrUpdate with optional fields ---

    test('addOrUpdate stores tags, folderId, and color', () async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Full',
        content: noteContent(),
        tags: ['a', 'b'],
        folderId: 'folder-1',
        color: '#FF0000',
      );
      final note = controller.notes.first;
      expect(note.tags, ['a', 'b']);
      expect(note.folderId, 'folder-1');
      expect(note.color, '#FF0000');
    });

    // --- Additional edge cases ---

    test('sorting empty list does not crash', () async {
      await controller.load();
      await controller.setSortBy(SortBy.titleAsc);
      expect(controller.notes, isEmpty);
      await controller.setSortBy(SortBy.dateAsc);
      expect(controller.notes, isEmpty);
    });

    test('search with empty term returns all notes', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'A', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'B', content: noteContent());
      controller.setSearchTerm('');
      expect(controller.notes.length, 2);
    });

    test('folder filter with no matching notes shows empty', () async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Note', content: noteContent());
      await controller.setSelectedFolder('nonexistent');
      expect(controller.notes, isEmpty);
    });

    test('plainText is pre-computed during note creation', () async {
      final note = makeNote(
        id: 'plain-test',
        title: 'Test',
        content: r'{"ops":[{"insert":"Hello World\n"}]}',
      );
      expect(note.plainText, 'Hello World\n');
    });

    test('plainText is empty for empty content', () async {
      final note = makeNote(id: 'plain-test-2', title: 'Empty', content: '');
      expect(note.plainText, '');
    });

    test('plainText handles malformed JSON gracefully', () async {
      final note =
          makeNote(id: 'plain-test-3', title: 'Bad JSON', content: '{invalid}');
      expect(note.plainText, '');
    });
  });
}
