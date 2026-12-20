import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/box_names.dart';
import 'package:fox/services/data_export.dart';
import 'package:fox/services/storage_service.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

void main() {
  group('DataExport', () {
    setUp(() async {
      await hiveTestSetup();
      StorageService.registerAdapters();
      await Hive.openBox<Note>(BoxNames.notes);
      await Hive.openBox<Folder>(BoxNames.folders);
    });

    tearDown(() async {
      await hiveTestTeardown();
    });

    test('includes every readable note, folder and setting', () async {
      await Hive.box<Note>(BoxNames.notes).put(
        'note-1',
        makeNote(
          id: 'note-1',
          title: 'Backup me',
          tags: ['a'],
          folderId: 'folder-1',
        ),
      );
      await Hive.box<Folder>(BoxNames.folders).put(
        'folder-1',
        Folder(id: 'folder-1', name: 'Work', createdAt: DateTime.utc(2024)),
      );
      await Hive.box<Folder>(BoxNames.folders).put(
        'folder-2',
        Folder(
          id: 'folder-2',
          name: 'Clients',
          createdAt: DateTime.utc(2024),
          parentId: 'folder-1',
        ),
      );
      await Hive.box<Settings>(BoxNames.settings).put(
        'app_settings',
        Settings(locale: 'de'),
      );

      final decoded =
          jsonDecode(DataExport.buildBackup()) as Map<String, dynamic>;

      final notes = decoded['notes'] as List;
      final folders = decoded['folders'] as List;
      final settings = decoded['settings'] as Map<String, dynamic>;

      expect(decoded['app'], 'fox');
      expect(notes.length, 1);
      expect((notes.first as Map<String, dynamic>)['title'], 'Backup me');
      expect(
        folders
            .cast<Map<String, dynamic>>()
            .firstWhere((f) => f['id'] == 'folder-1')['parentId'],
        isNull,
      );
      expect(
        folders
            .cast<Map<String, dynamic>>()
            .firstWhere((f) => f['id'] == 'folder-2')['parentId'],
        'folder-1',
      );
      expect(
        folders.cast<Map<String, dynamic>>().map((f) => f['name']),
        containsAll(['Work', 'Clients']),
      );
      expect(settings['themeMode'], 'system');
      expect(settings['showTagFilter'], isTrue);
      expect(settings['density'], Settings.comfortable);
    });

    test('skips a record it cannot decode and exports the rest', () async {
      await Hive.box<Note>(BoxNames.notes).close();
      final raw = await Hive.openBox<dynamic>(BoxNames.notes);
      await raw.put('good', makeNote(id: 'good', title: 'Readable'));
      // A Settings object in the notes box has typeId 2, so reading it as a
      // Note throws exactly like any record stored under the wrong type.
      await raw.put('bad', Settings());
      await raw.close();
      await Hive.openBox<Note>(BoxNames.notes);

      final decoded =
          jsonDecode(DataExport.buildBackup()) as Map<String, dynamic>;

      final notes = decoded['notes'] as List;
      expect(notes.length, 1);
      expect((notes.first as Map<String, dynamic>)['id'], 'good');
    });

    test('skips boxes that are not open instead of throwing', () async {
      await Hive.box<Note>(BoxNames.notes).close();
      await Hive.box<Folder>(BoxNames.folders).close();

      final decoded =
          jsonDecode(DataExport.buildBackup()) as Map<String, dynamic>;

      expect(decoded['notes'], isEmpty);
      expect(decoded['folders'], isEmpty);
    });
  });

  test('reads through the injected source, never the Hive registry', () {
    final decoded = jsonDecode(
      DataExport.buildBackup(boxes: const ClosedBoxSource()),
    ) as Map<String, dynamic>;

    expect(decoded['notes'], isEmpty);
    expect(decoded['folders'], isEmpty);
    expect(decoded['settings'], isNull);
  });
}
