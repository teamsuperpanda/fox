import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/box_names.dart';
import 'package:fox/services/schema_migrations.dart';
import 'package:fox/services/storage_service.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

void main() {
  group('StorageService', () {
    setUp(() async {
      await hiveTestSetup();
    });

    tearDown(() async {
      await hiveTestTeardown();
    });

    test('adapter is registered correctly', () {
      expect(Hive.isAdapterRegistered(2), isTrue);
    });

    test('can open and access settings box', () async {
      final box = Hive.box<Settings>(BoxNames.settings);
      expect(box, isNotNull);
    });

    test('records the schema version in its own box', () async {
      await StorageService.openBoxes();

      final schema = Hive.box<int>(BoxNames.schema);
      expect(schema.get(schemaVersionKey), currentSchemaVersion);
    });

    test('can store and retrieve Settings object', () async {
      final box = Hive.box<Settings>(BoxNames.settings);
      final settings = Settings(locale: 'en_US');

      await box.put('test_settings', settings);

      final retrieved = box.get('test_settings');
      expect(retrieved, isNotNull);
      expect(retrieved!.locale, equals('en_US'));
    });

    test('adapter correctly serializes and deserializes Settings', () async {
      final box = Hive.box<Settings>(BoxNames.settings);

      final fullSettings = Settings(locale: 'fr_FR');
      await box.put('full', fullSettings);
      final retrievedFull = box.get('full');
      expect(retrievedFull!.locale, equals('fr_FR'));

      final partialSettings = Settings();
      await box.put('partial', partialSettings);
      final retrievedPartial = box.get('partial');
      expect(retrievedPartial!.density, Settings.comfortable);
      expect(retrievedPartial.locale, isNull);
    });
  });
}
