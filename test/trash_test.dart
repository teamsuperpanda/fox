import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/schema_migrations.dart';

import 'test_helpers.dart';

class _ArmableWriteRepo extends MemoryRepo {
  bool failWrites = false;

  @override
  Future<void> upsert(Note note) {
    if (failWrites) return Future.error(StateError('write failed'));
    return super.upsert(note);
  }
}

class _GatedUpsertRepo extends MemoryRepo {
  bool block = false;
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<void> upsert(Note note) async {
    if (block) {
      started.complete();
      await resume.future;
    }
    await super.upsert(note);
  }
}

class _FailDeleteRepo extends MemoryRepo {
  String? failId;

  @override
  Future<void> delete(String id) {
    if (id == failId) return Future.error(StateError('delete failed'));
    return super.delete(id);
  }
}

Future<NotesController> _loaded(NotesController controller) async {
  await controller.load();
  return controller;
}

void main() {
  group('Trash', () {
    test('deleting hides the note and lists it in the trash', () async {
      final repo = MemoryRepo();
      final controller = await _loaded(NotesController(repo));
      await controller.mutations
          .addOrUpdate(title: 'Doomed', content: noteContent());
      final note = controller.notes.single;

      await controller.mutations.remove(note.id);

      expect(controller.notes, isEmpty);
      expect(controller.trash.single.id, note.id);
      expect(controller.trash.single.deletedAt, isNotNull);
    });

    test('restore returns the note to its folder and sort position', () async {
      final controller = await _loaded(NotesController(MemoryRepo()));
      await controller.mutations.folderWrites.addFolder('Work');
      final folderId = controller.folders.single.id;
      await controller.mutations.addOrUpdate(
        title: 'Alpha',
        content: noteContent(),
        folderId: folderId,
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await controller.mutations.addOrUpdate(
        title: 'Beta',
        content: noteContent(),
      );
      final alpha = controller.notes.firstWhere((n) => n.title == 'Alpha');
      final orderBefore = controller.notes.map((n) => n.id).toList();

      await controller.mutations.remove(alpha.id);
      expect(controller.notes.map((n) => n.title), ['Beta']);

      await controller.mutations.restore(alpha.id);

      expect(controller.notes.map((n) => n.id).toList(), orderBefore);
      expect(controller.find(alpha.id)?.folderId, folderId);
    });

    test('undo restores three deletes in reverse order', () async {
      final controller = await _loaded(NotesController(MemoryRepo()));
      for (final title in ['First', 'Second', 'Third']) {
        await controller.mutations.addOrUpdate(
          title: title,
          content: noteContent(),
        );
      }
      final ids = {
        for (final note in controller.notes) note.title: note.id,
      };

      await controller.mutations.remove(ids['First']!);
      await controller.mutations.remove(ids['Second']!);
      await controller.mutations.remove(ids['Third']!);
      expect(controller.notes, isEmpty);

      await controller.mutations.undoRemove();
      expect(controller.notes.map((n) => n.id), [ids['Third']]);
      await controller.mutations.undoRemove();
      expect(
        controller.notes.map((n) => n.id).toSet(),
        {ids['Second'], ids['Third']},
      );
      await controller.mutations.undoRemove();
      expect(
        controller.notes.map((n) => n.id).toSet(),
        {ids['First'], ids['Second'], ids['Third']},
      );
      expect(controller.lastRemovedNote, isNull);
    });

    test('a failed restore keeps the id on the undo stack', () async {
      final repo = _ArmableWriteRepo();
      final controller = await _loaded(NotesController(repo));
      await controller.mutations
          .addOrUpdate(title: 'First', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Second', content: noteContent());
      final first = controller.notes.firstWhere((n) => n.title == 'First');
      final second = controller.notes.firstWhere((n) => n.title == 'Second');

      await controller.mutations.remove(first.id);
      await controller.mutations.remove(second.id);

      repo.failWrites = true;
      await expectLater(
        controller.mutations.undoRemove(),
        throwsA(isA<StateError>()),
      );
      expect(controller.lastRemovedNote?.id, second.id);

      repo.failWrites = false;
      await controller.mutations.undoRemove();
      expect(controller.find(second.id), isNotNull);
    });

    test('two restores of one note append it only once', () async {
      final repo = _GatedUpsertRepo();
      final controller = await _loaded(NotesController(repo));
      await controller.mutations
          .addOrUpdate(title: 'Doomed', content: noteContent());
      final id = controller.notes.single.id;
      await controller.mutations.remove(id);

      repo.block = true;
      final first = controller.mutations.restore(id);
      final second = controller.mutations.restore(id);
      repo.resume.complete();
      await Future.wait([first, second]);

      expect(controller.notes.where((n) => n.id == id), hasLength(1));
      expect(controller.trash, isEmpty);
    });

    test('a permanent delete is not undone by an in-flight restore', () async {
      final repo = _GatedUpsertRepo();
      final controller = await _loaded(NotesController(repo));
      await controller.mutations
          .addOrUpdate(title: 'Doomed', content: noteContent());
      final id = controller.notes.single.id;
      await controller.mutations.remove(id);

      repo.block = true;
      final restoring = controller.mutations.restore(id);
      await repo.started.future;
      await controller.mutations.deleteNow(id);
      repo.resume.complete();
      await restoring;

      expect(controller.find(id), isNull);
      expect(controller.trash, isEmpty);
      expect(await repo.getAll(), isEmpty);
    });

    test('emptyTrash removes each note as its delete succeeds', () async {
      final repo = _FailDeleteRepo();
      final controller = await _loaded(NotesController(repo));
      for (final title in ['A', 'B', 'C']) {
        await controller.mutations
            .addOrUpdate(title: title, content: noteContent());
      }
      final ids = {
        for (final note in controller.notes) note.title: note.id,
      };
      await controller.mutations.remove(ids['A']!);
      await controller.mutations.remove(ids['B']!);
      await controller.mutations.remove(ids['C']!);

      repo.failId = ids['B'];
      await expectLater(controller.emptyTrash(), throwsA(anything));

      expect(controller.trash.map((n) => n.id), [ids['B'], ids['A']]);
      expect(controller.trash.any((n) => n.id == ids['C']), isFalse);
    });

    test('load purges trashed notes older than 30 days', () async {
      final repo = MemoryRepo();
      final now = DateTime.now();
      await repo.upsert(makeNote(
        id: 'active',
        title: 'Active',
      ));
      await repo.upsert(makeNote(
        id: 'old',
        title: 'Old',
        deletedAt: now.subtract(const Duration(days: 31)),
      ));
      await repo.upsert(makeNote(
        id: 'fresh',
        title: 'Fresh',
        deletedAt: now.subtract(const Duration(days: 29)),
      ));

      final controller = await _loaded(NotesController(repo));

      expect(controller.find('active'), isNotNull);
      expect(controller.trash.map((n) => n.id), ['fresh']);
      expect((await repo.getAll()).map((n) => n.id),
          containsAll(['active', 'fresh']));
      expect((await repo.getAll()).any((n) => n.id == 'old'), isFalse);
    });

    test('discard permanently removes a draft without trashing it', () async {
      final repo = MemoryRepo();
      final controller = await _loaded(NotesController(repo));
      await controller.mutations
          .addOrUpdate(title: 'Draft', content: noteContent());
      final id = controller.notes.single.id;

      await controller.mutations.deleteNow(id);

      expect(controller.notes, isEmpty);
      expect(controller.trash, isEmpty);
      expect(controller.lastRemovedNote, isNull);
      expect(await repo.getAll(), isEmpty);
    });

    test('deletedAt is a stored Note field', () {
      expect(Note.fieldNames, contains('deletedAt'));
    });

    test('the schema version was bumped for deletedAt, archive and settings',
        () {
      expect(currentSchemaVersion, 6);
      expect(schemaMigrations.keys, containsAll([2, 3, 4, 5]));
      for (var version = 1; version < currentSchemaVersion; version++) {
        expect(schemaMigrations, contains(version));
      }
    });
  });
}
