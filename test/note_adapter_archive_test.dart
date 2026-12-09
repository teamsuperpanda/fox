import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_adapter.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/models/settings_adapter.dart';
import 'package:fox/services/box_names.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

/// The pre-archivedAt note shape, kept so a stored record still reads.
class _NoteV8Adapter extends TypeAdapter<Note> {
  @override
  final int typeId = 3;

  @override
  Note read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, Note obj) {
    writer.writeByte(8);
    writer.writeByte(0);
    writer.write(obj.id);
    writer.writeByte(1);
    writer.write(obj.title);
    writer.writeByte(2);
    writer.write(obj.content);
    writer.writeByte(3);
    writer.write(obj.pinned);
    writer.writeByte(4);
    writer.write(obj.updatedAt.millisecondsSinceEpoch);
    writer.writeByte(5);
    writer.write(obj.tags);
    writer.writeByte(6);
    writer.write(obj.folderId);
    writer.writeByte(7);
    writer.write(obj.color);
  }
}

/// The pre-includeArchived settings shape, kept so a stored record still reads.
class _SettingsV11Adapter extends TypeAdapter<Settings> {
  @override
  final int typeId = 2;

  @override
  Settings read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, Settings obj) {
    writer.writeByte(11);
    writer.writeByte(0);
    writer.write(obj.themeMode);
    writer.writeByte(1);
    writer.write(obj.locale);
    writer.writeByte(2);
    writer.write(obj.showTags);
    writer.writeByte(3);
    writer.write(obj.alternatingColors);
    writer.writeByte(4);
    writer.write(obj.fabAnimation);
    writer.writeByte(5);
    writer.write(obj.showContent);
    writer.writeByte(6);
    writer.write(obj.sortBy);
    writer.writeByte(7);
    writer.write(obj.accentColor);
    writer.writeByte(8);
    writer.write(obj.searchScope);
    writer.writeByte(9);
    writer.write(obj.selectedFolderId);
    writer.writeByte(10);
    writer.write(obj.folderSorts);
  }
}

void main() {
  late Directory dir;

  setUp(() {
    dir = createHiveTestDir();
    Hive.init(dir.path);
  });

  tearDown(() async {
    await deleteHiveTestDir(dir);
  });

  test('NoteAdapter round-trips archivedAt', () async {
    Hive.resetAdapters();
    Hive.registerAdapter(NoteAdapter());
    final box = await Hive.openBox<Note>('notes_db');

    final archivedAt = DateTime.utc(2025, 6, 7, 8, 9);
    await box.put(
      'note-1',
      Note(
        id: 'note-1',
        title: 'Archived',
        content: '{}',
        pinned: false,
        updatedAt: DateTime.utc(2025),
        archivedAt: archivedAt,
      ),
    );

    final restored = box.get('note-1');
    expect(restored, isNotNull);
    expect(restored!.isArchived, isTrue);
    expect(
      restored.archivedAt!.millisecondsSinceEpoch,
      archivedAt.millisecondsSinceEpoch,
    );
  });

  test('a note record written before archivedAt reads as not archived',
      () async {
    Hive.resetAdapters();
    Hive.registerAdapter(_NoteV8Adapter());
    final writer = await Hive.openBox<Note>('notes_db');
    await writer.put(
      'note-1',
      Note(
        id: 'note-1',
        title: 'Legacy',
        content: '{}',
        pinned: false,
        updatedAt: DateTime.utc(2024),
      ),
    );
    await writer.close();

    Hive.resetAdapters();
    Hive.registerAdapter(NoteAdapter());
    final reader = await Hive.openBox<Note>('notes_db');
    final restored = reader.get('note-1')!;

    expect(restored.title, 'Legacy');
    expect(restored.isArchived, isFalse);
    expect(restored.archivedAt, isNull);
  });

  test('a settings record written before includeArchived reads as false',
      () async {
    Hive.resetAdapters();
    Hive.registerAdapter(_SettingsV11Adapter());
    final writer = await Hive.openBox<Settings>(BoxNames.settings);
    await writer.put(
      'app_settings',
      Settings(themeMode: 'dark', showTags: false),
    );
    await writer.close();

    Hive.resetAdapters();
    Hive.registerAdapter(SettingsAdapter());
    final reader = await Hive.openBox<Settings>(BoxNames.settings);
    final restored = reader.get('app_settings')!;

    expect(restored.themeMode, 'dark');
    expect(restored.showTags, isFalse);
    expect(restored.includeArchived, isFalse);
  });
}
