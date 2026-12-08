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

  /// Initialize Hive, register adapters, open the boxes and run migrations.
  ///
  /// Throws [SchemaMigrationException] when the boxes cannot be brought up to
  /// [currentSchemaVersion]; the caller shows the recovery screen in that case.
  /// A failure anywhere leaves the service uninitialised so [init] can be
  /// retried without restarting the process.
  ///
  /// [initFlutter] exists so tests can point Hive at a temporary directory
  /// without the path_provider platform plugin.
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

  /// Registers the adapters and opens every box, running ordered migrations.
  ///
  /// Exposed so tests can drive it against a fixture directory without
  /// `Hive.initFlutter`, which needs platform plugins.
  @visibleForTesting
  static Future<void> openBoxes({
    int targetVersion = currentSchemaVersion,
    Map<int, SchemaStep>? migrations,
  }) async {
    registerAdapters();

    final schemaBox = await Hive.openBox<int>(BoxNames.schema);
    final notesBox = await Hive.openBox<Note>(BoxNames.notes);
    final foldersBox = await Hive.openBox<Folder>(BoxNames.folders);

    // Settings are not user data: a broken settings box must not stop the
    // app from opening. SettingsService falls back to defaults when the box
    // is unavailable.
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

  /// The version the boxes are at, or null when they hold nothing yet.
  ///
  /// A missing key matches both a brand new install and a database written
  /// before versioning existed, and only the data boxes tell them apart.
  /// Replaying the legacy steps on an empty database would run migrations
  /// against boxes they never wrote.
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
