import 'dart:io';

import 'package:flutter/widgets.dart' show FileImage;
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note_content.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:path/path.dart' as p;

import 'test_helpers.dart';

Document _documentWithImages(List<String> images) {
  return Document.fromJson([
    {'insert': 'A note\n'},
    for (final image in images) ...[
      {
        'insert': {'image': image},
      },
      {'insert': '\n'},
    ],
  ]);
}

NoteContent _contentWithImages(List<String> images) =>
    contentOf(_documentWithImages(images));

void main() {
  group('Note.embeddedImagePaths', () {
    test('returns every image embed path', () {
      final note = makeNote(
        content: _contentWithImages(['attachments/a.jpg', 'attachments/b.png'])
            .deltaJson,
      );
      expect(note.embeddedImagePaths, [
        'attachments/a.jpg',
        'attachments/b.png',
      ]);
    });

    test('is empty without image embeds', () {
      final note = makeNote(
        content: r'{"ops":[{"insert":"plain\n"}]}',
      );
      expect(note.embeddedImagePaths, isEmpty);
    });

    test('is empty for corrupt content', () {
      expect(makeNote(content: '{nope}').embeddedImagePaths, isEmpty);
    });
  });

  group('ImageStore', () {
    late Directory root;
    late ImageStore store;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('fox_images');
      store = ImageStore(rootPath: root.path);
    });

    tearDown(() async {
      if (root.existsSync()) await root.delete(recursive: true);
    });

    Future<File> attachment(String name) async {
      final dir = Directory(p.join(root.path, ImageStore.attachmentsDirectory));
      await dir.create(recursive: true);
      return File(p.join(dir.path, name))..writeAsBytesSync([1, 2, 3]);
    }

    test('is ready when a root is supplied', () {
      expect(store.isReady, isTrue);
      expect(store.isSupported, isTrue);
    });

    test('save copies the file into attachments and returns a relative path',
        () async {
      final source = File(p.join(root.path, 'picked.jpg'))
        ..writeAsBytesSync([9, 8, 7]);

      final relative = await store.save(source.path);

      expect(p.basename(p.dirname(relative)), 'attachments');
      expect(p.extension(relative), '.jpg');
      final saved = File(p.join(root.path, relative));
      expect(saved.existsSync(), isTrue);
      expect(saved.readAsBytesSync(), [9, 8, 7]);
      expect(source.existsSync(), isTrue);
    });

    test('imageProvider resolves a stored relative path', () async {
      final file = await attachment('one.png');
      final provider = store.imageProvider(
        p.join('attachments', p.basename(file.path)),
      );
      expect(provider, isA<FileImage>());
      expect((provider! as FileImage).file.path, file.path);
    });

    test('imageProvider returns null when the store is not ready', () {
      expect(ImageStore().imageProvider('attachments/x.jpg'), isNull);
    });

    test('imageProvider rejects paths outside attachments', () async {
      File(p.join(root.path, 'settings.hive')).writeAsBytesSync([1]);

      expect(store.imageProvider(p.join('..', 'settings.hive')), isNull);
      expect(
        store.imageProvider(p.join('attachments', '..', 'settings.hive')),
        isNull,
      );
    });

    test('deleteUnreferenced removes only unreferenced attachments', () async {
      final kept = await attachment('keep.jpg');
      final dropped = await attachment('drop.jpg');
      final keptPath = p.join('attachments', 'keep.jpg');
      final droppedPath = p.join('attachments', 'drop.jpg');

      await store.deleteUnreferenced(
        [keptPath, droppedPath],
        stillReferenced: [keptPath],
      );

      expect(kept.existsSync(), isTrue);
      expect(dropped.existsSync(), isFalse);
    });

    test('deleteUnreferenced ignores paths outside attachments', () async {
      final outside = File(p.join(root.path, 'outside.jpg'))
        ..writeAsBytesSync([1]);

      await store.deleteUnreferenced([p.join('..', 'outside.jpg')]);

      expect(outside.existsSync(), isTrue);
    });

    test('deleteUnreferenced tolerates missing files', () async {
      await expectLater(
        store.deleteUnreferenced(['attachments/missing.jpg']),
        completes,
      );
    });

    test('restoreAttachment ignores paths outside attachments', () async {
      await store.restoreAttachment(p.join('..', 'outside.jpg'), [1]);

      expect(File(p.join(root.path, 'outside.jpg')).existsSync(), isFalse);
    });
  });

  group('NotesController image cleanup', () {
    late Directory root;
    late ImageStore store;
    late MemoryRepo repo;
    late NotesController controller;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('fox_images_cleanup');
      store = ImageStore(rootPath: root.path);
      repo = MemoryRepo();
      controller = NotesController(repo, imageStore: store);
      await controller.load();
    });

    tearDown(() async {
      if (root.existsSync()) await root.delete(recursive: true);
    });

    Future<File> attachment(String name) async {
      final dir = Directory(p.join(root.path, ImageStore.attachmentsDirectory));
      await dir.create(recursive: true);
      return File(p.join(dir.path, name))..writeAsBytesSync([1]);
    }

    test('removing a note keeps its images for undo', () async {
      final image = await attachment('a.jpg');
      final relative = p.join('attachments', 'a.jpg');
      await controller.mutations.addOrUpdate(
        title: 'With image',
        content: contentOf(
          Document.fromJson([
            {'insert': 'text\n'},
            {
              'insert': {'image': relative},
            },
            {'insert': '\n'},
          ]),
        ),
      );
      final id = controller.notes.single.id;

      await controller.mutations.remove(id);

      expect(image.existsSync(), isTrue);
      expect(controller.lastRemovedNote?.embeddedImagePaths, [relative]);

      await controller.mutations.undoRemove();
      expect(controller.notes.single.id, id);
      expect(image.existsSync(), isTrue);
    });

    test('removing a second note keeps both notes images for sequential undo',
        () async {
      final firstImage = await attachment('first.jpg');
      final secondImage = await attachment('second.jpg');
      await controller.mutations.addOrUpdate(
        title: 'First',
        content: _contentWithImages(['attachments/first.jpg']),
      );
      await controller.mutations.addOrUpdate(
        title: 'Second',
        content: _contentWithImages(['attachments/second.jpg']),
      );

      final first = controller.notes.firstWhere((n) => n.title == 'First');
      final second = controller.notes.firstWhere((n) => n.title == 'Second');

      await controller.mutations.remove(first.id);
      await controller.mutations.remove(second.id);

      expect(firstImage.existsSync(), isTrue);
      expect(secondImage.existsSync(), isTrue);

      await controller.mutations.undoRemove();
      expect(controller.notes.single.id, second.id);
      expect(secondImage.existsSync(), isTrue);

      await controller.mutations.undoRemove();
      expect(controller.find(first.id), isNotNull);
      expect(firstImage.existsSync(), isTrue);
    });

    test('a trashed note keeps its image until it is deleted permanently',
        () async {
      final shared = await attachment('shared.jpg');
      const relative = 'attachments/shared.jpg';
      for (final title in ['A', 'B']) {
        await controller.mutations.addOrUpdate(
          title: title,
          content: _contentWithImages([relative]),
        );
      }
      final ids = [
        for (final title in ['A', 'B'])
          controller.notes.firstWhere((n) => n.title == title).id,
      ];

      await controller.mutations.remove(ids[0]);
      await controller.mutations.remove(ids[1]);
      expect(shared.existsSync(), isTrue,
          reason: 'the trash still owns the image');

      await controller.mutations.deleteNow(ids[0]);
      expect(shared.existsSync(), isTrue, reason: 'B is still trashed');

      await controller.mutations.deleteNow(ids[1]);
      expect(shared.existsSync(), isFalse);
    });

    test('an image still referenced by another note is kept', () async {
      final shared = await attachment('shared.jpg');
      await controller.mutations.addOrUpdate(
        title: 'First',
        content: _contentWithImages(['attachments/shared.jpg']),
      );
      await controller.mutations.addOrUpdate(
        title: 'Second',
        content: _contentWithImages(['attachments/shared.jpg']),
      );
      await controller.mutations
          .addOrUpdate(title: 'Third', content: contentOf(Document()));

      final first = controller.notes.firstWhere((n) => n.title == 'First');
      final third = controller.notes.firstWhere((n) => n.title == 'Third');

      await controller.mutations.remove(first.id);
      await controller.mutations.remove(third.id);

      expect(shared.existsSync(), isTrue);
    });

    test('removing an image from a note keeps it while undo is possible',
        () async {
      final image = await attachment('removed.jpg');
      await controller.mutations.addOrUpdate(
        title: 'Edited',
        content: _contentWithImages(['attachments/removed.jpg']),
      );
      final id = controller.notes.single.id;

      await controller.mutations.addOrUpdate(
        id: id,
        title: 'Edited',
        content: contentOf(
          Document.fromJson([
            {'insert': 'text only\n'},
          ]),
        ),
      );

      // An autosave cannot prove undo history is gone; a later sweep clears it.
      expect(image.existsSync(), isTrue);

      await controller.load();
      expect(image.existsSync(), isFalse);
    });

    test('a picked image undone before the first save is deleted', () async {
      final source = File(p.join(root.path, 'picked.jpg'))
        ..writeAsBytesSync([1]);
      final relative = await store.save(source.path);
      expect(File(p.join(root.path, relative)).existsSync(), isTrue);

      await controller.mutations.addOrUpdate(
        title: 'No image',
        content: contentOf(Document.fromJson([
          {'insert': 'text only\n'},
        ])),
      );

      expect(File(p.join(root.path, relative)).existsSync(), isFalse);
    });

    test('the startup sweep removes an orphan file', () async {
      final orphan = await attachment('orphan.jpg');
      expect(orphan.existsSync(), isTrue);

      await controller.load();

      expect(orphan.existsSync(), isFalse);
    });

    test('the startup sweep is skipped while a note is unparseable', () async {
      final kept = await attachment('kept.jpg');
      await repo.upsert(
        makeNote(content: '{"ops":[{"insert":"truncated'),
      );

      await controller.load();

      expect(kept.existsSync(), isTrue);
    });

    test('the startup sweep is skipped while a trashed note is unparseable',
        () async {
      final kept = await attachment('kept.jpg');
      await repo.upsert(makeNote(
        id: 'broken',
        content: '{"ops":[{"insert":"truncated',
        deletedAt: DateTime.now(),
      ));

      await controller.load();

      expect(kept.existsSync(), isTrue);
    });

    test('the startup sweep is skipped while an archived note is unparseable',
        () async {
      final kept = await attachment('kept.jpg');
      await repo.upsert(makeNote(
        id: 'broken',
        content: '{"ops":[{"insert":"truncated',
        archivedAt: DateTime.now(),
      ));

      await controller.load();

      expect(kept.existsSync(), isTrue);
    });

    test('the startup sweep is skipped while a record is unreadable', () async {
      final kept = await attachment('kept.jpg');
      repo.unreadable = 1;

      await controller.load();

      expect(kept.existsSync(), isTrue);
    });

    test('an image-only note is not rejected as empty', () async {
      await attachment('only.jpg');

      await controller.mutations.addOrUpdate(
        title: '',
        content: _contentWithImages(['attachments/only.jpg']),
      );

      expect(controller.notes.single.embeddedImagePaths, [
        'attachments/only.jpg',
      ]);
    });

    test('adding an image keeps the file', () async {
      final image = await attachment('added.jpg');
      await controller.mutations
          .addOrUpdate(title: 'New', content: contentOf(Document()));
      final id = controller.notes.single.id;

      await controller.mutations.addOrUpdate(
        id: id,
        title: 'New',
        content: _contentWithImages(['attachments/added.jpg']),
      );

      expect(image.existsSync(), isTrue);
    });
  });
}
