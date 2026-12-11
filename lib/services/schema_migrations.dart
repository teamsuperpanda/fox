import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:hive_ce/hive.dart';

/// On-disk schema version. Bump for every model or adapter change.
/// Field indices and typeIds are permanent; append fields and add a migration.
///
/// v2 added folder `icon`/`color`; v3 added note `deletedAt`; v4 added the
/// settings list `density`; v5 added the settings `hapticsEnabled` flag; v6
/// added note `archivedAt` and the settings `includeArchived` flag. All are
/// read with a default by the tolerant adapters.
const int currentSchemaVersion = 6;

/// Pre-versioning releases wrote the 2.1.1 schema, which is version 1.
const int legacySchemaVersion = 1;

/// Key in `schema_db` that stores [currentSchemaVersion].
const String schemaVersionKey = 'schemaVersion';

/// Boxes a migration step may read and rewrite.
class SchemaBoxes {
  const SchemaBoxes({
    required this.notes,
    required this.folders,
    required this.settings,
  });

  final Box<Note> notes;
  final Box<Folder> folders;

  /// Null when the settings box could not be opened; settings are not user data.
  final Box<Settings>? settings;
}

/// One ordered migration step. Step `n` upgrades schema `n` to `n + 1`.
typedef SchemaStep = Future<void> Function(SchemaBoxes boxes);

/// Ordered migrations keyed by the version they upgrade from; every step is a
/// no-op because the adapters read the older shapes.
const Map<int, SchemaStep> schemaMigrations = {
  1: _addFolderAppearance,
  2: _addNoteDeletedAt,
  3: _addSettingsDensity,
  4: _addHapticsSetting,
  5: _addNoteArchivedAt,
};

Future<void> _addFolderAppearance(SchemaBoxes boxes) => Future<void>.value();

Future<void> _addNoteDeletedAt(SchemaBoxes boxes) => Future<void>.value();

Future<void> _addSettingsDensity(SchemaBoxes boxes) => Future<void>.value();

Future<void> _addHapticsSetting(SchemaBoxes boxes) => Future<void>.value();

/// The tolerant adapters read a pre-field record as unarchived, so the stored
/// shape needs no rewrite: a pass over every note here was thousands of
/// sequential writes before the first frame. Kept as a no-op step so the
/// version chain stays contiguous.
Future<void> _addNoteArchivedAt(SchemaBoxes boxes) => Future<void>.value();

/// Raised when the stored schema cannot be brought up to the current version.
class SchemaMigrationException implements Exception {
  const SchemaMigrationException(this.message);

  final String message;

  @override
  String toString() => 'SchemaMigrationException: $message';
}

/// Runs migrations [from]..[to] in order. Throws [SchemaMigrationException] for
/// a newer database or a missing step. The caller stores the new version only
/// after the last step, so a failed run replays on next start; every step must
/// therefore be idempotent.
Future<void> runSchemaMigrations({
  required int from,
  required int to,
  required SchemaBoxes boxes,
  Map<int, SchemaStep>? migrations,
}) async {
  if (to < from) {
    throw SchemaMigrationException(
      'Database schema v$from is newer than this app supports (v$to). '
      'Update Fox to open your notes.',
    );
  }
  final registry = migrations ?? schemaMigrations;
  for (var version = from; version < to; version++) {
    final step = registry[version];
    if (step == null) {
      throw SchemaMigrationException(
        'No migration registered from v$version to v${version + 1}.',
      );
    }
    await step(boxes);
  }
}
