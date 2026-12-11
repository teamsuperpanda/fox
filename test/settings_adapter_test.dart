import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/models/settings_adapter.dart';
import 'package:fox/services/box_names.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

/// The pre-density record shape (fieldCount 11), kept so a stored record still
/// reads.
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

/// The pre-search-scope record shape, kept so a stored record still reads.
class _SettingsV8Adapter extends TypeAdapter<Settings> {
  @override
  final int typeId = 2;

  @override
  Settings read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, Settings obj) {
    writer.writeByte(8);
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
  }
}

/// The field set before `hapticsEnabled`, so the default can be checked.
class _SettingsV12Adapter extends TypeAdapter<Settings> {
  @override
  final int typeId = 2;

  @override
  Settings read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, Settings obj) {
    writer.writeByte(12);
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
    writer.writeByte(11);
    writer.write(obj.density);
  }
}

void main() {
  group('SettingsAdapter', () {
    late Directory dir;

    setUp(() {
      dir = createHiveTestDir();
      Hive.init(dir.path);
    });

    tearDown(() async {
      await deleteHiveTestDir(dir);
    });

    test('round-trips all fields through a box', () async {
      Hive.resetAdapters();
      Hive.registerAdapter(SettingsAdapter());
      final box = await Hive.openBox<Settings>(BoxNames.settings);
      final original = Settings(
        themeMode: 'dark',
        locale: 'fr',
        showTags: false,
        showContent: false,
        alternatingColors: true,
        fabAnimation: false,
        hapticsEnabled: false,
        sortBy: 'titleAsc',
        accentColor: '#8B9A6B',
        searchScope: 'folder',
        density: Settings.compact,
        includeArchived: true,
      );

      await box.put('app_settings', original);
      await box.close();
      final reopened = await Hive.openBox<Settings>(BoxNames.settings);
      final restored = reopened.get('app_settings')!;

      expect(restored.themeMode, 'dark');
      expect(restored.locale, 'fr');
      expect(restored.showTags, isFalse);
      expect(restored.showContent, isFalse);
      expect(restored.alternatingColors, isTrue);
      expect(restored.fabAnimation, isFalse);
      expect(restored.hapticsEnabled, isFalse);
      expect(restored.sortBy, 'titleAsc');
      expect(restored.accentColor, '#8B9A6B');
      expect(restored.searchScope, 'folder');
      expect(restored.density, Settings.compact);
      expect(restored.includeArchived, isTrue);
      await reopened.close();
    });

    test('round-trips the onboarding flags through a box', () async {
      Hive.resetAdapters();
      Hive.registerAdapter(SettingsAdapter());
      final box = await Hive.openBox<Settings>(BoxNames.settings);
      await box.put(
        'app_settings',
        Settings(
          themeMode: 'system',
          onboardingComplete: true,
          swipeHintShown: true,
        ),
      );
      await box.close();
      final reopened = await Hive.openBox<Settings>(BoxNames.settings);
      final restored = reopened.get('app_settings')!;

      expect(restored.onboardingComplete, isTrue);
      expect(restored.swipeHintShown, isTrue);
      await reopened.close();
    });

    test('an eleven-field record reads back with the new defaults', () async {
      Hive.resetAdapters();
      Hive.registerAdapter(_SettingsV11Adapter());
      final writer = await Hive.openBox<Settings>(BoxNames.settings);
      await writer.put(
        'app_settings',
        Settings(themeMode: 'light', showTags: false, sortBy: 'titleDesc'),
      );
      await writer.close();

      Hive.resetAdapters();
      Hive.registerAdapter(SettingsAdapter());
      final reader = await Hive.openBox<Settings>(BoxNames.settings);
      final restored = reader.get('app_settings')!;

      expect(restored.themeMode, 'light');
      expect(restored.sortBy, 'titleDesc');
      expect(restored.includeArchived, isFalse);
      expect(restored.density, Settings.comfortable);
      expect(restored.hapticsEnabled, isTrue);
      await reader.close();
    });

    test('a twelve-field record reads back with includeArchived false',
        () async {
      Hive.resetAdapters();
      Hive.registerAdapter(_SettingsV12Adapter());
      final writer = await Hive.openBox<Settings>(BoxNames.settings);
      await writer.put(
        'app_settings',
        Settings(
          themeMode: 'light',
          showTags: false,
          density: Settings.compact,
        ),
      );
      await writer.close();

      Hive.resetAdapters();
      Hive.registerAdapter(SettingsAdapter());
      final reader = await Hive.openBox<Settings>(BoxNames.settings);
      final restored = reader.get('app_settings')!;

      expect(restored.themeMode, 'light');
      expect(restored.showTags, isFalse);
      expect(restored.density, Settings.compact);
      expect(restored.includeArchived, isFalse);
      await reader.close();
    });

    test('an eight-field record reads back with search scope all', () async {
      Hive.resetAdapters();
      Hive.registerAdapter(_SettingsV8Adapter());
      final writer = await Hive.openBox<Settings>(BoxNames.settings);
      await writer.put(
        'app_settings',
        Settings(
          themeMode: 'light',
          showTags: false,
          sortBy: 'titleDesc',
        ),
      );
      await writer.close();

      Hive.resetAdapters();
      Hive.registerAdapter(SettingsAdapter());
      final reader = await Hive.openBox<Settings>(BoxNames.settings);
      final restored = reader.get('app_settings')!;

      expect(restored.themeMode, 'light');
      expect(restored.showTags, isFalse);
      expect(restored.sortBy, 'titleDesc');
      expect(restored.searchScope, 'all');
      expect(restored.density, Settings.comfortable);
      await reader.close();
    });
  });
}
