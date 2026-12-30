import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/export_encryption.dart';
import 'package:fox/services/export/export_service.dart';
import 'package:fox/services/export/import_service.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:path/path.dart' as p;

import 'test_helpers.dart';

FoxExportArchive buildArchive({
  List<Note>? notes,
  List<Folder>? folders,
}) {
  return FoxExportArchive(
    exportedAt: DateTime.utc(2026, 11, 7, 8, 9, 10),
    appVersion: '3.0.0+21',
    notes: notes ??
        [
          makeNote(
            id: 'note-1',
            title: 'Groceries',
            content: r'[{"insert":"milk\n"}]',
            pinned: true,
            updatedAt: DateTime.utc(2026, 3, 4, 5, 6, 7),
            tags: ['home', 'food'],
            folderId: 'folder-1',
            color: '#FF5252',
          ),
        ],
    folders: folders ??
        [
          Folder(
            id: 'folder-1',
            name: 'Home',
            createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
          ),
        ],
    settings: Settings(),
  );
}

/// Records whether the backup existed when the first write happened.
class _RecordingRepo extends MemoryRepo {
  _RecordingRepo(this.backupDir);

  final Directory backupDir;
  bool? backupPresentOnFirstWrite;

  void _record() {
    backupPresentOnFirstWrite ??= backupDir.existsSync() &&
        backupDir.listSync().any((e) => e.path.endsWith('.json'));
  }

  @override
  Future<void> upsert(Note note) async {
    _record();
    await super.upsert(note);
  }

  @override
  Future<void> upsertAll(List<Note> notes) async {
    _record();
    await super.upsertAll(notes);
  }

  @override
  Future<void> upsertFolder(Folder folder) async {
    _record();
    await super.upsertFolder(folder);
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fox_import_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('round trip: exported archive imports into an empty library', () async {
    final repo = MemoryRepo();
    await repo.init();
    final source = buildArchive().encode();

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
      clock: () => DateTime.utc(2026, 12, 9),
    ).importJson(source);

    final notes = await repo.getAll();
    final folders = await repo.getAllFolders();
    expect(result.addedNotes, 1);
    expect(result.addedFolders, 1);
    expect(notes, hasLength(1));
    expect(folders, hasLength(1));
    expect(
      FoxExportArchive.noteToJson(notes.single),
      FoxExportArchive.noteToJson(buildArchive().notes.single),
    );
    expect(folders.single.name, 'Home');
    expect(notes.single.folderId, folders.single.id);
  });

  test('round trip: exported images restore into a fresh attachment store',
      () async {
    final sourceRoot = Directory('${tempDir.path}/source');
    final targetRoot = Directory('${tempDir.path}/target');
    final sourceAttachments =
        Directory(p.join(sourceRoot.path, ImageStore.attachmentsDirectory))
          ..createSync(recursive: true);
    File(p.join(sourceAttachments.path, 'photo.png'))
        .writeAsBytesSync([1, 2, 3]);
    final note = makeNote(
      id: 'note-1',
      title: 'Photo',
      content: '[{"insert":{"image":"attachments/photo.png"}},'
          r'{"insert":"\n"}]',
    );
    final export = await FoxExporter(
      imageStore: ImageStore(rootPath: sourceRoot.path),
      clock: () => DateTime.utc(2026, 11, 7),
      appVersion: () async => '3.0.0+21',
    ).export(
      notes: [note],
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );

    final archive = ZipDecoder().decodeBytes(export.bytes);
    expect(archive.findFile('attachments/photo.png'), isNotNull);

    final repo = MemoryRepo();
    await repo.init();
    final targetStore = ImageStore(rootPath: targetRoot.path);
    final result = await FoxImporter(
      repository: repo,
      backupDirectory: Directory('${tempDir.path}/backups'),
      imageStore: targetStore,
    ).importBytes(export.bytes);

    expect(result.addedNotes, 1);
    final restored = File(p.join(targetRoot.path, 'attachments', 'photo.png'));
    expect(restored.existsSync(), isTrue);
    expect(restored.readAsBytesSync(), [1, 2, 3]);
    expect(targetStore.imageProvider('attachments/photo.png'), isNotNull);
  });

  test('an older backup without image entries still imports', () async {
    final repo = MemoryRepo();
    await repo.init();
    final store =
        ImageStore(rootPath: Directory('${tempDir.path}/target').path);

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
      imageStore: store,
    ).importJson(buildArchive().encode());

    expect(result.addedNotes, 1);
    expect(await store.usage(), (bytes: 0, count: 0));
  });

  test('an archived note survives export and import', () async {
    final source = NotesController(MemoryRepo());
    await source.load();
    await source.mutations.addOrUpdate(title: 'Live', content: noteContent());
    await source.mutations
        .addOrUpdate(title: 'Shelved', content: noteContent());
    final archivedId =
        source.notes.firstWhere((note) => note.title == 'Shelved').id;
    await source.mutations.archiveWrites.archive(archivedId);

    final export = await FoxExporter(
      clock: () => DateTime.utc(2026, 11, 7),
      appVersion: () async => '3.0.0+21',
    ).export(
      notes: source.allNotes,
      folders: source.folders,
      settings: source.settings,
      outputDirectory: tempDir,
    );

    final repo = MemoryRepo();
    await repo.init();
    await FoxImporter(repository: repo, backupDirectory: tempDir)
        .importBytes(export.bytes);

    final restored =
        (await repo.getAll()).firstWhere((note) => note.id == archivedId);
    expect(export.noteCount, 2);
    expect(restored.archivedAt, isNotNull);
  });

  test('importing the same archive twice does not duplicate notes', () async {
    final repo = MemoryRepo();
    await repo.init();
    final source = buildArchive().encode();
    final importer = FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
      clock: () => DateTime.utc(2026, 12, 9),
    );

    await importer.importJson(source);
    final second = await importer.importJson(source);

    expect(await repo.getAll(), hasLength(1));
    expect(await repo.getAllFolders(), hasLength(1));
    expect(second.addedNotes, 0);
    expect(second.skippedNotes, 1);
  });

  test('a newer imported note replaces the older stored one', () async {
    final repo = MemoryRepo();
    await repo.init();
    final older = makeNote(
      id: 'note-1',
      title: 'Old',
      updatedAt: DateTime.utc(2026),
    );
    final newer = makeNote(
      id: 'note-1',
      title: 'New',
      updatedAt: DateTime.utc(2026, 6),
    );
    await repo.upsert(older);

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
    ).importJson(buildArchive(notes: [newer], folders: []).encode());

    expect(result.updatedNotes, 1);
    expect((await repo.getAll()).single.title, 'New');
  });

  test('an archive-only change keeps a newer stored body', () async {
    final repo = MemoryRepo();
    await repo.init();
    final stored = makeNote(
      id: 'note-1',
      title: 'Stored',
      content: r'[{"insert":"newer body\n"}]',
      updatedAt: DateTime.utc(2026, 6),
    );
    final imported = makeNote(
      id: 'note-1',
      title: 'Old import',
      content: r'[{"insert":"older body\n"}]',
      updatedAt: DateTime.utc(2026),
      archivedAt: DateTime.utc(2026),
    );
    await repo.upsert(stored);

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
    ).importJson(buildArchive(notes: [imported], folders: []).encode());

    expect(result.updatedNotes, 1);
    final saved = (await repo.getAll()).single;
    expect(saved.title, 'Stored');
    expect(saved.content, stored.content);
    expect(saved.updatedAt, stored.updatedAt);
    expect(saved.archivedAt, isNotNull);
  });

  test('an import never resurrects a trashed note', () async {
    final repo = MemoryRepo();
    await repo.init();
    final trashed = makeNote(
      id: 'note-1',
      title: 'Trashed',
      updatedAt: DateTime.utc(2026),
      deletedAt: DateTime.utc(2026, 2),
    );
    final imported = makeNote(
      id: 'note-1',
      title: 'Resurrected',
      updatedAt: DateTime.utc(2026, 6),
    );
    await repo.upsert(trashed);

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
    ).importJson(buildArchive(notes: [imported], folders: []).encode());

    expect(result.skippedNotes, 1);
    final saved = (await repo.getAll()).single;
    expect(saved.title, 'Trashed');
    expect(saved.deletedAt, isNotNull);
  });

  test('a corrupt envelope is rejected with no partial writes', () async {
    final repo = _RecordingRepo(tempDir);
    await repo.init();
    await repo.upsert(makeNote(id: 'keep'));
    repo.backupPresentOnFirstWrite = null;

    await expectLater(
      FoxImporter(repository: repo, backupDirectory: tempDir)
          .importJson('{"format": "fox-backup",'),
      throwsA(isA<ExportFormatException>()),
    );

    expect((await repo.getAll()).single.id, 'keep');
    expect(await repo.getAllFolders(), isEmpty);
    expect(repo.backupPresentOnFirstWrite, isNull);
  });

  test('a newer schema version is rejected with a readable message', () async {
    final repo = MemoryRepo();
    await repo.init();
    final json = buildArchive().toJson()
      ..['schemaVersion'] = FoxExportArchive.currentSchemaVersion + 1;

    await expectLater(
      FoxImporter(repository: repo, backupDirectory: tempDir)
          .importJson(const JsonEncoder().convert(json)),
      throwsA(
        isA<ExportFormatException>().having(
          (e) => e.message,
          'message',
          contains('Update Fox List'),
        ),
      ),
    );
    expect(await repo.getAll(), isEmpty);
  });

  test('writes a pre-import backup before the first mutation', () async {
    final repo = _RecordingRepo(tempDir);
    await repo.init();
    await repo.upsert(makeNote(id: 'existing', title: 'Mine'));
    repo.backupPresentOnFirstWrite = null;

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
      clock: () => DateTime.utc(2026, 12, 9),
    ).importJson(buildArchive().encode());

    expect(repo.backupPresentOnFirstWrite, isTrue);
    expect(result.backup.existsSync(), isTrue);
    final backup = FoxExportArchive.decode(
      result.backup.readAsStringSync(),
    );
    expect(backup.notes.single.id, 'existing');
  });

  test('folder names merge case-insensitively', () async {
    final repo = MemoryRepo();
    await repo.init();
    await repo.upsertFolder(
      Folder(
        id: 'existing-folder',
        name: 'home',
        createdAt: DateTime.utc(2026),
      ),
    );

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: tempDir,
    ).importJson(buildArchive().encode());

    expect(result.addedFolders, 0);
    expect(await repo.getAllFolders(), hasLength(1));
    expect((await repo.getAll()).single.folderId, 'existing-folder');
  });

  test('an encrypted export reopens in the app and keeps folder parents',
      () async {
    final repo = MemoryRepo();
    await repo.init();
    final source = buildArchive(folders: [
      Folder(id: 'parent', name: 'Work', createdAt: DateTime.utc(2026)),
      Folder(
        id: 'child',
        name: 'Clients',
        createdAt: DateTime.utc(2026),
        parentId: 'parent',
      ),
    ]);
    final exported = await FoxExporter(
      clock: () => DateTime.utc(2026, 12, 9),
      appVersion: () async => '3.0.0+21',
      iterations: 1000,
    ).export(
      notes: source.notes,
      folders: source.folders,
      settings: source.settings,
      outputDirectory: tempDir,
      passphrase: 'correct horse battery',
    );

    final result = await FoxImporter(
      repository: repo,
      backupDirectory: Directory('${tempDir.path}/backups'),
    ).importBytes(exported.bytes, passphrase: 'correct horse battery');

    expect(result.addedNotes, 1);
    final folders = await repo.getAllFolders();
    final parent = folders.firstWhere((folder) => folder.name == 'Work');
    final child = folders.firstWhere((folder) => folder.name == 'Clients');
    expect(child.parentId, parent.id);
  });

  test('a wrong passphrase writes nothing', () async {
    final repo = _RecordingRepo(tempDir);
    await repo.init();
    await repo.upsert(makeNote(id: 'keep'));
    repo.backupPresentOnFirstWrite = null;
    final container = await ExportEncryption.seal(
      utf8.encode(buildArchive().encode()),
      'correct horse battery',
      iterations: 1000,
    );

    await expectLater(
      FoxImporter(repository: repo, backupDirectory: tempDir)
          .importBytes(container, passphrase: 'wrong horse battery'),
      throwsA(isA<ExportDecryptionException>()),
    );

    expect((await repo.getAll()).single.id, 'keep');
    expect(await repo.getAllFolders(), isEmpty);
    expect(repo.backupPresentOnFirstWrite, isNull);
    expect(tempDir.listSync().where((e) => e.path.endsWith('.json')), isEmpty);
  });

  test('an encrypted backup without a passphrase is refused', () async {
    final repo = MemoryRepo();
    await repo.init();
    final container = await ExportEncryption.seal(
      utf8.encode(buildArchive().encode()),
      'correct horse battery',
      iterations: 1000,
    );

    await expectLater(
      FoxImporter(repository: repo, backupDirectory: tempDir)
          .importBytes(container),
      throwsA(isA<ExportDecryptionException>()),
    );
    expect(await repo.getAll(), isEmpty);
  });
}
