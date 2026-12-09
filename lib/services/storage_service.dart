import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/folder_adapter.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_adapter.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/models/settings_adapter.dart';
import 'package:fox/services/box_names.dart';
import 'package:fox/services/schema_migrations.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

class StorageService {
  static bool _inited = false;

  /// Whether [init] has completed successfully.
  static bool get isInitialised => _inited;

  /// Initialize Hive, open the boxes and run migrations. Throws
  /// [SchemaMigrationException] so the caller can show the recovery screen; a
  /// failure leaves the service uninitialised so [init] can be retried.
  /// [initFlutter] lets tests avoid the path_provider platform plugin.
  static Future<void> init({Future<void> Function()? initFlutter}) async {
    if (_inited) return;
    try {
      await (initFlutter ?? Hive.initFlutter)();
      await openBoxes();
      _inited = true;
    } catch (e) {
      _inited = false;
      rethrow;
    }
  }

  /// Registers the adapters and opens every box, running migrations. Exposed so
  /// tests can drive it without `Hive.initFlutter`.
  @visibleForTesting
  static Future<void> openBoxes({
    int targetVersion = currentSchemaVersion,
    Map<int, SchemaStep>? migrations,
  }) async {
    registerAdapters();

    final schemaBox = await Hive.openBox<int>(BoxNames.schema);
    final notesBox = await Hive.openBox<Note>(BoxNames.notes);
    final foldersBox = await Hive.openBox<Folder>(BoxNames.folders);

    // Settings are not user data: a broken settings box must not stop the app;
    // SettingsService falls back to defaults when the box is unavailable.
    Box<Settings>? settingsBox;
    try {
      settingsBox = await Hive.openBox<Settings>(BoxNames.settings);
    } catch (e) {
      debugPrint(
          'StorageService: settings box unavailable, using defaults: $e');
    }

    final boxes = SchemaBoxes(
      notes: notesBox,
      folders: foldersBox,
      settings: settingsBox,
    );
    await runSchemaMigrations(
      from: _storedVersion(schemaBox, boxes) ?? targetVersion,
      to: targetVersion,
      boxes: boxes,
      migrations: migrations,
    );
    await schemaBox.put(schemaVersionKey, targetVersion);
  }

  /// The stored schema version, or null when the boxes hold nothing yet. Only
  /// the data boxes tell a new install from a pre-versioning one, and running
  /// legacy steps on empty boxes would migrate data that was never written.
  static int? _storedVersion(Box<int> schemaBox, SchemaBoxes boxes) {
    final stored = schemaBox.get(schemaVersionKey);
    if (stored != null) return stored;
    final isEmpty = boxes.notes.isEmpty &&
        boxes.folders.isEmpty &&
        (boxes.settings?.isEmpty ?? true);
    return isEmpty ? null : legacySchemaVersion;
  }

  static void registerAdapters() {
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(SettingsAdapter());
    }
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(NoteAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(FolderAdapter());
    }
  }

  /// Allows a retry after a failed [init] or a fresh start in tests.
  @visibleForTesting
  static void reset() {
    _inited = false;
  }
}
