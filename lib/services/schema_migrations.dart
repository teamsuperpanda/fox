import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:hive_ce/hive.dart';

/// On-disk schema version. Bump for every model or adapter change.
/// Field indices and typeIds are permanent; append fields and add a migration.
///
/// 2 added `Note.archivedAt` as field 8.
const int currentSchemaVersion = 2;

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

/// Ordered migrations keyed by the version they upgrade from.
const Map<int, SchemaStep> schemaMigrations = {
  1: _rewriteNotesWithArchivedAt,
};

/// v2 appended `archivedAt`; rewriting each note through the adapter gives it
/// the new field shape, and an already-migrated note rewrites unchanged.
Future<void> _rewriteNotesWithArchivedAt(SchemaBoxes boxes) async {
  for (final key in boxes.notes.keys.toList()) {
    final note = boxes.notes.get(key);
    if (note != null) await boxes.notes.put(key, note.copyWith());
  }
}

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
