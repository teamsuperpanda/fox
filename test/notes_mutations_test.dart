import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_mutations.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/view_preferences.dart';

import 'test_helpers.dart';

/// Returns two records that both decode with an empty id, as a stored map
/// missing `id` would.
class _DuplicateIdRepo extends MemoryRepo {
  @override
  Future<List<Note>> getAll() async => [
        Note(
          id: '',
          title: 'First duplicate',
          content: '{}',
          pinned: false,
          updatedAt: DateTime(2026),
        ),
        Note(
          id: '',
          title: 'Second duplicate',
          content: '{}',
          pinned: false,
          updatedAt: DateTime(2026),
        ),
        Note(
          id: 'keeper',
          title: 'Keeper',
          content: '{}',
          pinned: false,
          updatedAt: DateTime(2026),
        ),
      ];
}

void main() {
  group('NotesMutations', () {
    late MemoryRepo repo;
    late ViewPreferences preferences;
    late NotesMutations mutations;
    late int changes;

    setUp(() async {
      repo = MemoryRepo();
      preferences = ViewPreferences(SettingsService());
      changes = 0;
      mutations = NotesMutations(
        repo,
        preferences: preferences,
        onChanged: () => changes++,
      );
      await mutations.load();
    });

    Future<Note> addNote({
      String title = 'Note',
      List<String> tags = const [],
      String? folderId,
    }) async {
      await mutations.addOrUpdate(
        title: title,
        content: noteContent(),
        tags: tags,
        folderId: folderId,
      );
      return mutations.notes.last;
    }

    test('addOrUpdate stores the note and reports the change', () async {
      await addNote(title: ' First ');

      expect(mutations.notes.single.title, 'First');
      expect(await repo.getAll(), hasLength(1));
      expect(changes, 1);
    });

    test('addOrUpdate refuses an empty note', () {
      expect(
        () => mutations.addOrUpdate(
          title: '   ',
          content: noteContent(),
        ),
        throwsArgumentError,
      );
    });

    test('addOrUpdate refuses to overwrite unparseable content', () async {
      final broken = Note(
        id: 'broken',
        title: 'Broken',
        content: 'not a delta',
        pinned: false,
        updatedAt: DateTime(2026),
      );
      await repo.upsert(broken);
      await mutations.load();

      expect(
        () => mutations.addOrUpdate(
          id: 'broken',
          title: 'New',
          content: noteContent('body'),
        ),
        throwsStateError,
      );
    });

    test('setPinned writes the new value', () async {
      final note = await addNote();
      await mutations.setPinned(note.id, true);

      expect(mutations.find(note.id)!.pinned, isTrue);
      expect((await repo.getAll()).single.pinned, isTrue);
    });

    test('remove deletes the note and undoRemove restores it', () async {
      final note = await addNote();
      await mutations.remove(note.id);

      expect(mutations.notes, isEmpty);
      expect(mutations.lastRemovedNote?.id, note.id);

      await mutations.undoRemove();
      expect(mutations.notes.single.id, note.id);
      expect(mutations.lastRemovedNote, isNull);
    });

    test('removing from the middle keeps the remaining lookups working',
        () async {
      final first = await addNote(title: 'First');
      final middle = await addNote(title: 'Middle');
      final last = await addNote(title: 'Last');

      await mutations.remove(middle.id);

      expect(mutations.notes.map((note) => note.id), [first.id, last.id]);
      expect(mutations.find(first.id)?.title, 'First');
      expect(mutations.find(last.id)?.title, 'Last');
      expect(mutations.find(middle.id), isNull);
    });

    test('removing an id drops every record that shares it', () async {
      final repo = _DuplicateIdRepo();
      final duplicates = NotesMutations(repo, preferences: preferences);
      await duplicates.load();

      expect(duplicates.notes, hasLength(3));
      await duplicates.remove('');

      expect(duplicates.notes.single.id, 'keeper');
      expect(duplicates.find(''), isNull);
      expect(duplicates.find('keeper')?.title, 'Keeper');
    });

    test('the undo stack keeps only the last 20 notes', () async {
      for (var i = 0; i < 21; i++) {
        final note = await addNote(title: 'Note $i');
        await mutations.remove(note.id);
      }

      expect(mutations.lastRemovedNote?.title, 'Note 20');
      expect(changes, 42);
    });

    test('archive removes the note from the live list and restore returns it',
        () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      final note = await addNote(folderId: work.id);

      await mutations.archiveWrites.archive(note.id);
      expect(mutations.notes, isEmpty);
      expect(mutations.archived.single.id, note.id);

      await mutations.archiveWrites.unarchive(note.id);
      expect(mutations.archived, isEmpty);
      expect(mutations.notes.single.id, note.id);
      expect(mutations.notes.single.folderId, work.id);
      expect(mutations.notes.single.updatedAt, note.updatedAt);
    });

    test('editing an archived note keeps it archived', () async {
      final note = await addNote(title: 'Kept');
      await mutations.archiveWrites.archive(note.id);

      await mutations.addOrUpdate(
        id: note.id,
        title: 'Edited',
        content: noteContent('body'),
      );

      expect(mutations.notes, isEmpty);
      expect(mutations.archived.single.title, 'Edited');
      expect(mutations.archived.single.archivedAt, isNotNull);
      expect((await repo.getAll()).single.archivedAt, isNotNull);
    });

    test('pinning an archived note does not duplicate it into the live list',
        () async {
      final note = await addNote();
      await mutations.archiveWrites.archive(note.id);

      await mutations.setPinned(note.id, true);

      expect(mutations.notes, isEmpty);
      expect(mutations.archived.single.pinned, isTrue);
      expect((await repo.getAll()).single.pinned, isTrue);
    });

    test('moving an archived note does not duplicate it into the live list',
        () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      final note = await addNote();
      await mutations.archiveWrites.archive(note.id);

      final move = await mutations.moveToFolder(note.id, work.id);

      expect(mutations.notes, isEmpty);
      expect(mutations.archived.single.folderId, work.id);

      await mutations.undoMove(move);
      expect(mutations.notes, isEmpty);
      expect(mutations.archived.single.folderId, isNull);
    });

    test('unarchive clears a folder deleted while the note was archived',
        () async {
      await mutations.folderWrites.addFolder('Temp');
      final folderId = mutations.folders.single.id;
      final note = await addNote(folderId: folderId);
      await mutations.archiveWrites.archive(note.id);
      await mutations.folderWrites.deleteFolder(folderId);

      await mutations.archiveWrites.unarchive(note.id);

      expect(mutations.notes.single.folderId, isNull);
    });

    test('moveToFolder files a note and undoMove puts it back', () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      final note = await addNote();

      final move = await mutations.moveToFolder(note.id, work.id);
      expect(mutations.find(note.id)!.folderId, work.id);
      expect(mutations.canUndoMove, isTrue);

      await mutations.undoMove(move);
      expect(mutations.find(note.id)!.folderId, isNull);
      expect(mutations.canUndoMove, isFalse);
    });

    test('a stale undoMove leaves a newer move alone', () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      final note = await addNote();

      final first = await mutations.moveToFolder(note.id, work.id);
      await mutations.moveToFolder(note.id, null);
      await mutations.undoMove(first);

      expect(mutations.find(note.id)!.folderId, isNull);
    });

    test('renameTag merges duplicates and moves the selected tag', () async {
      await addNote(tags: ['work']);
      await addNote(tags: ['work', 'job']);
      preferences.selectTag('work');

      expect(await mutations.renameTag('work', 'JOB'), isTrue);

      expect(mutations.notes.every((n) => n.tags.contains('job')), isTrue);
      expect(mutations.notes.any((n) => n.tags.contains('work')), isFalse);
      expect(preferences.selectedTag, 'job');
    });

    test('undoRenameTag restores the old tags and the selected tag', () async {
      await addNote(tags: ['work']);
      preferences.selectTag('work');
      await mutations.renameTag('work', 'job');

      await mutations.undoRenameTag();

      expect(mutations.notes.single.tags, ['work']);
      expect(preferences.selectedTag, 'work');
    });

    test('deleteTag clears the tag and the selected tag', () async {
      await addNote(tags: ['work', 'home']);
      preferences.selectTag('work');

      await mutations.deleteTag('work');

      expect(mutations.notes.single.tags, ['home']);
      expect(preferences.selectedTag, isNull);
    });

    test('folders nest one level and reject an unknown parent', () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      await mutations.folderWrites.addFolder('Recipes', parentId: work.id);
      final recipes = mutations.folders.last;

      expect(recipes.parentId, work.id);
      expect(
        () => mutations.folderWrites.addFolder('Deep', parentId: recipes.id),
        throwsArgumentError,
      );
      expect(
        () => mutations.folderWrites.addFolder('Lost', parentId: 'missing'),
        throwsArgumentError,
      );
    });

    test('renameFolder changes the stored name', () async {
      await mutations.folderWrites.addFolder('Old');
      await mutations.folderWrites
          .renameFolder(mutations.folders.single.id, ' New ');

      expect(mutations.folders.single.name, 'New');
    });

    test('deleteFolder unfiles members, reparents children and undoes',
        () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      await mutations.folderWrites.addFolder('Recipes', parentId: work.id);
      final recipes = mutations.folders.last;
      final note = await addNote(folderId: work.id);

      await mutations.folderWrites.deleteFolder(work.id);

      expect(mutations.folders.single.id, recipes.id);
      expect(mutations.folders.single.parentId, isNull);
      expect(mutations.find(note.id)!.folderId, isNull);
      expect(mutations.folderWrites.lastDeletedFolder?.id, work.id);

      await mutations.folderWrites.undoDeleteFolder();

      expect(mutations.folders.first.id, work.id);
      expect(
        mutations.folders.firstWhere((f) => f.id == recipes.id).parentId,
        work.id,
      );
      expect(mutations.find(note.id)!.folderId, work.id);
    });

    test('deleteFolder moves the filter to unfiled and clears its sort',
        () async {
      await mutations.folderWrites.addFolder('Work');
      final work = mutations.folders.single;
      preferences.selectedFolderId = work.id;
      await preferences.setFolderSort(work.id, 'titleAsc');

      await mutations.folderWrites.deleteFolder(work.id);

      expect(preferences.selectedFolderId, AppConstants.unfiledFolderId);
      expect(preferences.folderSort(work.id), isNull);
    });
  });
}
