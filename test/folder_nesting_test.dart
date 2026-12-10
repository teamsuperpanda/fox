import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';

import 'test_helpers.dart';

void main() {
  group('Folder nesting', () {
    late MemoryRepo repo;
    late NotesController controller;

    setUp(() async {
      repo = MemoryRepo();
      controller = NotesController(repo);
    });

    test('a folder can have one level of children', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.rootFolders.single;

      await controller.mutations.folderWrites
          .addFolder('Recipes', parentId: work.id);

      expect(controller.childFolders(work.id).single.name, 'Recipes');
      expect(controller.folderPath(work.id), 'Work');
      expect(
        controller.folderPath(controller.childFolders(work.id).single.id),
        'Work / Recipes',
      );
    });

    test('a third level is rejected', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.rootFolders.single;
      await controller.mutations.folderWrites
          .addFolder('Recipes', parentId: work.id);
      final recipes = controller.childFolders(work.id).single;

      expect(
        () => controller.mutations.folderWrites
            .addFolder('Cakes', parentId: recipes.id),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('an unknown parent is rejected', () async {
      await controller.load();
      expect(
        () => controller.mutations.folderWrites
            .addFolder('Orphan', parentId: 'missing'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('moving a note files it and undo restores the old folder', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.mutations.folderWrites.addFolder('Personal');
      final work = controller.folders.firstWhere((f) => f.name == 'Work');
      final personal =
          controller.folders.firstWhere((f) => f.name == 'Personal');
      await controller.mutations.addOrUpdate(
        title: 'File me',
        content: noteContent(),
        folderId: work.id,
      );
      final note = controller.notes.single;
      final previousUpdatedAt = note.updatedAt;

      await controller.mutations.moveToFolder(note.id, personal.id);

      expect(controller.find(note.id)?.folderId, personal.id);
      expect(controller.canUndoMove, isTrue);

      await controller.mutations.undoMove();

      final restored = controller.find(note.id);
      expect(restored?.folderId, work.id);
      expect(restored?.updatedAt, previousUpdatedAt);
      expect(controller.canUndoMove, isFalse);
    });

    test('undoing a stale snackbar reverts that move, not the newest one',
        () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.mutations.folderWrites.addFolder('Personal');
      final work = controller.folders.firstWhere((f) => f.name == 'Work');
      final personal =
          controller.folders.firstWhere((f) => f.name == 'Personal');
      await controller.mutations.addOrUpdate(
        title: 'File me',
        content: noteContent(),
        folderId: work.id,
      );
      final note = controller.notes.single;

      final first =
          await controller.mutations.moveToFolder(note.id, personal.id);
      await controller.mutations.moveToFolder(note.id, null);

      // An older snackbar's Undo must not revert the newest move.
      await controller.mutations.undoMove(first);

      expect(controller.find(note.id)?.folderId, isNull);
      expect(controller.canUndoMove, isTrue);

      await controller.mutations.undoMove();

      expect(controller.find(note.id)?.folderId, personal.id);
      expect(controller.canUndoMove, isFalse);
    });

    test('undo after the source folder was deleted leaves the note unfiled',
        () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.folders.single;
      await controller.mutations.addOrUpdate(
        title: 'File me',
        content: noteContent(),
        folderId: work.id,
      );
      final note = controller.notes.single;
      final move = await controller.mutations.moveToFolder(note.id, null);

      await controller.mutations.folderWrites.deleteFolder(work.id);
      await controller.mutations.undoMove(move);

      // The old folder is gone, so the note must not point at a ghost id.
      expect(controller.find(note.id)?.folderId, isNull);
    });

    test('moving a note to unfiled clears its folder', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.folders.single;
      await controller.mutations.addOrUpdate(
        title: 'File me',
        content: noteContent(),
        folderId: work.id,
      );
      final note = controller.notes.single;

      await controller.mutations.moveToFolder(note.id, null);

      expect(controller.find(note.id)?.folderId, isNull);
    });

    test('deleting a parent reparents children and unfiles their notes',
        () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.rootFolders.single;
      await controller.mutations.folderWrites
          .addFolder('Recipes', parentId: work.id);
      final recipes = controller.childFolders(work.id).single;

      await repo.upsert(
        makeNote(id: 'in-parent', title: 'In parent', folderId: work.id),
      );
      await repo.upsert(
        makeNote(id: 'in-child', title: 'In child', folderId: recipes.id),
      );
      await controller.load();

      await controller.mutations.folderWrites.deleteFolder(work.id);

      expect(controller.folders.map((f) => f.id), [recipes.id]);
      expect(controller.childFolders(work.id), isEmpty);
      expect(controller.folders.single.parentId, isNull);
      expect(controller.find('in-parent')?.folderId, isNull);
      expect(controller.find('in-child')?.folderId, isNull);
    });

    test('a failed delete leaves the tree untouched', () async {
      final failing = _FailingRepo();
      final controller = NotesController(failing);
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.rootFolders.single;
      await controller.mutations.folderWrites
          .addFolder('Recipes', parentId: work.id);
      await controller.mutations.addOrUpdate(
        title: 'In parent',
        content: noteContent(),
        folderId: work.id,
      );

      await expectLater(
        controller.mutations.folderWrites.deleteFolder(work.id),
        throwsA(isA<StateError>()),
      );

      // Nothing was written, in memory or in storage.
      final stored = await failing.getAllFolders();
      expect(stored.map((f) => f.id), contains(work.id));
      expect(stored.singleWhere((f) => f.name == 'Recipes').parentId, work.id);
      expect(controller.folders.map((f) => f.id), contains(work.id));
      expect(controller.childFolders(work.id).single.name, 'Recipes');
    });

    test('deleting a child folder unfiles only its notes', () async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.rootFolders.single;
      await controller.mutations.folderWrites
          .addFolder('Recipes', parentId: work.id);
      final recipes = controller.childFolders(work.id).single;
      await repo.upsert(
        makeNote(id: 'in-parent', title: 'In parent', folderId: work.id),
      );
      await repo.upsert(
        makeNote(id: 'in-child', title: 'In child', folderId: recipes.id),
      );
      await controller.load();

      await controller.mutations.folderWrites.deleteFolder(recipes.id);

      expect(controller.folders.single.id, work.id);
      expect(controller.find('in-child')?.folderId, isNull);
      expect(controller.find('in-parent')?.folderId, work.id);
    });
  });
}

class _FailingRepo extends MemoryRepo {
  @override
  Future<void> upsertAll(List<Note> notes) async =>
      throw StateError('disk full');
}
