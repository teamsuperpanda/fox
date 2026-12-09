import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/bootstrap.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/storage_service.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fox_bootstrap_test');
    StorageService.reset();
    Hive.init(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    StorageService.reset();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  group('bootstrap', () {
    test('builds the bundle from injected storage, repository and settings',
        () async {
      final settingsService = SettingsService();

      final bundle = await bootstrap(
        initStorage: () async {},
        createRepository: MockRepository.new,
        createSettingsService: () => settingsService,
      );

      expect(StorageService.isInitialised, isTrue);
      expect(bundle.notesController, isA<NotesController>());
      expect(bundle.settingsService, same(settingsService));
      expect(bundle.themeProvider, isNotNull);
      expect(bundle.localeProvider, isNotNull);
    });

    test('propagates a storage failure so the caller can retry', () async {
      await expectLater(
        bootstrap(
          initStorage: () async => throw StateError('storage failed'),
          createRepository: MockRepository.new,
        ),
        throwsA(isA<StateError>()),
      );
      expect(StorageService.isInitialised, isFalse);
    });
  });
}
