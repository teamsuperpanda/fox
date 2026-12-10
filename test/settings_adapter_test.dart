import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/models/settings_adapter.dart';
import 'package:fox/services/box_names.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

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

    test('round-trips all nine fields through a box', () async {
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
        sortBy: 'titleAsc',
        accentColor: '#8B9A6B',
        searchScope: 'folder',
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
      expect(restored.sortBy, 'titleAsc');
      expect(restored.accentColor, '#8B9A6B');
      expect(restored.searchScope, 'folder');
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
      await reader.close();
    });
  });
}
