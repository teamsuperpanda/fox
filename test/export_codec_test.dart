import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';

import 'test_helpers.dart';

void main() {
  group('FoxExportArchive', () {
    final updatedAt = DateTime.utc(2026, 3, 4, 5, 6, 7);
    final createdAt = DateTime.utc(2026, 1, 2, 3, 4, 5);

    FoxExportArchive buildArchive() => FoxExportArchive(
          exportedAt: DateTime.utc(2026, 11, 7, 8, 9, 10),
          appVersion: '2.1.1+20',
          notes: [
            makeNote(
              id: 'note-1',
              title: 'Groceries',
              content: r'[{"insert":"milk\n"}]',
              pinned: true,
              updatedAt: updatedAt,
              tags: ['home', 'food'],
              folderId: 'folder-1',
              color: '#FF5252',
              remindAt: DateTime.utc(2026, 4, 5, 6, 7),
            ),
          ],
          folders: [
            Folder(
              id: 'folder-1',
              name: 'Home',
              createdAt: createdAt,
              icon: 'home',
              color: '#AB47BC',
            ),
          ],
          settings: Settings(
            locale: 'pt_BR',
            showTags: false,
            showTagFilter: false,
            showContent: false,
            alternatingColors: true,
            fabAnimation: false,
            hapticsEnabled: false,
            sortBy: 'titleAsc',
            accentColor: '#8B9A6B',
            searchScope: 'folder',
            density: Settings.compact,
            includeArchived: true,
            standaloneTags: const ['idea'],
          ),
        );

    test('round-trips every persisted note field', () {
      final archive = buildArchive();
      final decoded = FoxExportArchive.decode(archive.encode());

      expect(decoded.schemaVersion, FoxExportArchive.currentSchemaVersion);
      expect(decoded.appVersion, '2.1.1+20');
      expect(decoded.exportedAt, DateTime.utc(2026, 11, 7, 8, 9, 10));
      expect(decoded.notes, hasLength(1));

      final note = decoded.notes.single;
      expect(note.id, 'note-1');
      expect(note.title, 'Groceries');
      expect(note.content, r'[{"insert":"milk\n"}]');
      expect(note.pinned, isTrue);
      expect(note.updatedAt, updatedAt);
      expect(note.tags, ['home', 'food']);
      expect(note.folderId, 'folder-1');
      expect(note.color, '#FF5252');
      expect(note.remindAt, DateTime.utc(2026, 4, 5, 6, 7));
    });

    test('round-trips every folder field including nesting', () {
      final decoded = FoxExportArchive.decode(buildArchive().encode());

      expect(decoded.folders.single.id, 'folder-1');
      expect(decoded.folders.single.name, 'Home');
      expect(decoded.folders.single.createdAt, createdAt);
      expect(decoded.folders.single.parentId, isNull);
      expect(decoded.folders.single.icon, 'home');
      expect(decoded.folders.single.color, '#AB47BC');
    });

    test('writes one key per Folder field', () {
      final folder = Folder(
        id: 'folder-1',
        name: 'Home',
        createdAt: createdAt,
        parentId: 'parent',
        icon: 'home',
        color: '#AB47BC',
      );

      expect(
        FoxExportArchive.folderToJson(folder).keys.toSet(),
        Folder.fieldNames.toSet(),
      );
    });

    test('keeps a nested folder parent', () {
      final archive = FoxExportArchive(
        exportedAt: DateTime.utc(2026),
        appVersion: 'test',
        notes: const [],
        folders: [
          Folder(id: 'parent', name: 'Work', createdAt: createdAt),
          Folder(
            id: 'child',
            name: 'Clients',
            createdAt: createdAt,
            parentId: 'parent',
          ),
        ],
        settings: Settings(),
      );

      final decoded = FoxExportArchive.decode(archive.encode());
      final child = decoded.folders.firstWhere((f) => f.id == 'child');
      expect(child.parentId, 'parent');
    });

    test('writes one key per Note field', () {
      final note = makeNote(
        id: 'note-1',
        title: 'Groceries',
        updatedAt: updatedAt,
        tags: ['home'],
        folderId: 'folder-1',
        color: '#FF5252',
      );

      expect(
        FoxExportArchive.noteToJson(note).keys.toSet(),
        Note.fieldNames.toSet(),
      );
    });

    test('round-trips every Note field', () {
      final note = makeNote(
        id: 'note-1',
        title: 'Groceries',
        content: r'[{"insert":"milk\n"}]',
        pinned: true,
        updatedAt: updatedAt,
        tags: ['home'],
        folderId: 'folder-1',
        color: '#FF5252',
        deletedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
        remindAt: DateTime.utc(2026, 2, 3, 4, 5, 6),
        archivedAt: DateTime.utc(2026, 1, 3, 4, 5, 6),
      );
      final archive = FoxExportArchive(
        exportedAt: DateTime.utc(2026),
        appVersion: 'test',
        notes: [note],
        folders: const [],
        settings: Settings(),
      );

      final decoded = FoxExportArchive.decode(archive.encode()).notes.single;
      final expected = <String, Object?>{
        'id': note.id,
        'title': note.title,
        'content': note.content,
        'pinned': note.pinned,
        'updatedAt': note.updatedAt,
        'tags': note.tags,
        'folderId': note.folderId,
        'color': note.color,
        'deletedAt': note.deletedAt,
        'remindAt': note.remindAt,
        'archivedAt': note.archivedAt,
      };
      final actual = <String, Object?>{
        'id': decoded.id,
        'title': decoded.title,
        'content': decoded.content,
        'pinned': decoded.pinned,
        'updatedAt': decoded.updatedAt,
        'tags': decoded.tags,
        'folderId': decoded.folderId,
        'color': decoded.color,
        'deletedAt': decoded.deletedAt,
        'remindAt': decoded.remindAt,
        'archivedAt': decoded.archivedAt,
      };

      expect(expected.keys.toSet(), Note.fieldNames.toSet());
      for (final field in Note.fieldNames) {
        expect(actual[field], expected[field], reason: 'dropped "$field"');
      }
    });

    test('round-trips settings', () {
      final decoded = FoxExportArchive.decode(buildArchive().encode());

      final settings = decoded.settings;
      expect(settings.locale, 'pt_BR');
      expect(settings.locale, 'pt_BR');
      expect(settings.showTags, isFalse);
      expect(settings.showTagFilter, isFalse);
      expect(settings.showContent, isFalse);
      expect(settings.alternatingColors, isTrue);
      expect(settings.fabAnimation, isFalse);
      expect(settings.hapticsEnabled, isFalse);
      expect(settings.sortBy, 'titleAsc');
      expect(settings.accentColor, '#8B9A6B');
      expect(settings.searchScope, 'folder');
      expect(settings.density, Settings.compact);
      expect(settings.includeArchived, isTrue);
      expect(settings.standaloneTags, ['idea']);
    });

    test('ignores a legacy stored theme mode', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      (json['settings'] as Map<String, dynamic>)['themeMode'] = 'dark';

      final decoded = FoxExportArchive.decode(jsonEncode(json));

      expect(decoded.settings.locale, 'pt_BR');
      expect(
        FoxExportArchive.settingsToJson(decoded.settings)['themeMode'],
        'system',
      );
    });

    test('defaults a missing tag filter flag to visible', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      (json['settings'] as Map<String, dynamic>).remove('showTagFilter');

      final decoded = FoxExportArchive.decode(jsonEncode(json));
      expect(decoded.settings.showTagFilter, isTrue);
    });

    test('defaults a missing search scope to all', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      (json['settings'] as Map<String, dynamic>).remove('searchScope');

      final decoded = FoxExportArchive.decode(jsonEncode(json));
      expect(decoded.settings.searchScope, 'all');
    });

    test('writes a manifest with note and folder counts', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      final manifest = json['manifest'] as Map<String, dynamic>;

      expect(manifest['notes'], 1);
      expect(manifest['folders'], 1);
      expect(json['format'], FoxExportArchive.formatId);
      expect(json['schemaVersion'], FoxExportArchive.currentSchemaVersion);
    });

    test('rejects a newer schema version with a readable message', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      json['schemaVersion'] = FoxExportArchive.currentSchemaVersion + 1;

      expect(
        () => FoxExportArchive.decode(jsonEncode(json)),
        throwsA(
          isA<ExportFormatException>().having(
            (e) => e.message,
            'message',
            contains('Update Fox List'),
          ),
        ),
      );
    });

    test('rejects files that are not a Fox List backup', () {
      expect(
        () => FoxExportArchive.decode('{"notes": []}'),
        throwsA(isA<ExportFormatException>()),
      );
      expect(
        () => FoxExportArchive.decode('not json at all'),
        throwsA(isA<ExportFormatException>()),
      );
      expect(
        () => FoxExportArchive.decode('[]'),
        throwsA(isA<ExportFormatException>()),
      );
    });

    test('rejects a backup whose manifest was stripped', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      json.remove('manifest');

      expect(
        () => FoxExportArchive.decode(jsonEncode(json)),
        throwsA(
          isA<ExportFormatException>().having(
            (e) => e.message,
            'message',
            contains('no manifest'),
          ),
        ),
      );
    });

    test('rejects a truncated archive whose manifest disagrees', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      (json['notes'] as List<dynamic>).clear();

      expect(
        () => FoxExportArchive.decode(jsonEncode(json)),
        throwsA(
          isA<ExportFormatException>().having(
            (e) => e.message,
            'message',
            contains('incomplete'),
          ),
        ),
      );
    });

    test('rejects a note without an id', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      (json['notes'] as List<dynamic>).clear();
      json['notes'] = [
        {'title': 'no id'},
      ];
      (json['manifest'] as Map<String, dynamic>)['notes'] = 1;

      expect(
        () => FoxExportArchive.decode(jsonEncode(json)),
        throwsA(isA<ExportFormatException>()),
      );
    });

    test('rejects a malformed timestamp', () {
      final json = jsonDecode(buildArchive().encode()) as Map<String, dynamic>;
      final note =
          (json['notes'] as List<dynamic>).single as Map<String, dynamic>;
      note['updatedAt'] = 'yesterday';

      expect(
        () => FoxExportArchive.decode(jsonEncode(json)),
        throwsA(isA<ExportFormatException>()),
      );
    });

    test('handles an empty library', () {
      final archive = FoxExportArchive(
        exportedAt: DateTime.utc(2026),
        appVersion: 'test',
        notes: const [],
        folders: const [],
        settings: Settings(),
      );
      final decoded = FoxExportArchive.decode(archive.encode());

      expect(decoded.notes, isEmpty);
      expect(decoded.folders, isEmpty);
      expect(decoded.settings.locale, isNull);
    });
  });
}
