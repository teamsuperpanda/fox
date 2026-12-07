import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/markdown_codec.dart';

/// App version written into an export envelope. Kept in sync with
/// `pubspec.yaml`; the envelope is versioned separately by schemaVersion.
const String foxAppVersion = '3.0.0+21';

/// Raised when an export cannot be written.
class ExportException implements Exception {
  const ExportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A single progress tick while an export is running.
@immutable
class ExportProgress {
  const ExportProgress({
    required this.completed,
    required this.total,
    required this.stage,
  });

  final int completed;
  final int total;
  final String stage;

  double get fraction => total == 0 ? 1 : completed / total;
}

/// Result of a completed export.
@immutable
class ExportResult {
  const ExportResult({
    required this.archive,
    required this.noteCount,
    required this.folderCount,
    required this.bytes,
  });

  /// The `.zip` file written on disk.
  final File archive;
  final int noteCount;
  final int folderCount;

  /// Raw bytes of the archive, already on disk. Exposed for encrypted export.
  final Uint8List bytes;
}

/// Builds a Fox export archive: `fox-backup.json`, a Markdown tree and a
/// README, zipped together. Read-only with respect to the source notes.
class FoxExporter {
  FoxExporter({
    DateTime Function()? clock,
    this.appVersion = foxAppVersion,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final String appVersion;

  /// Writes `fox-export-YYYYMMDD-HHMM.zip` into [outputDirectory].
  Future<ExportResult> export({
    required List<Note> notes,
    required List<Folder> folders,
    required Settings settings,
    required Directory outputDirectory,
    ValueChanged<ExportProgress>? onProgress,
  }) async {
    if (!outputDirectory.existsSync()) {
      await outputDirectory.create(recursive: true);
    }
    final now = _clock();
    final files = _archiveFiles(
      notes: notes,
      folders: folders,
      settings: settings,
      now: now,
      onProgress: onProgress,
    );
    final bytes =
        await _writeZip(files, outputDirectory, now, notes.length, onProgress);

    return ExportResult(
      archive: File('${outputDirectory.path}/fox-export-${_stamp(now)}.zip'),
      noteCount: notes.length,
      folderCount: folders.length,
      bytes: bytes,
    );
  }

  /// The JSON envelope, the Markdown tree and the README, in zip order.
  List<ArchiveFile> _archiveFiles({
    required List<Note> notes,
    required List<Folder> folders,
    required Settings settings,
    required DateTime now,
    ValueChanged<ExportProgress>? onProgress,
  }) {
    final folderNames = <String, String>{
      for (final folder in folders) folder.id: folder.name,
    };
    final envelope = FoxExportArchive(
      exportedAt: now,
      appVersion: appVersion,
      notes: notes,
      folders: folders,
      settings: settings,
    );
    return <ArchiveFile>[
      ArchiveFile.string(FoxExportArchive.jsonFileName, envelope.encode()),
      ..._markdownFiles(notes, folderNames, onProgress),
      ArchiveFile.string(
        'README.txt',
        _readme(now: now, notes: notes.length, folders: folders.length),
      ),
    ];
  }

  Future<Uint8List> _writeZip(
    List<ArchiveFile> files,
    Directory outputDirectory,
    DateTime now,
    int noteCount,
    ValueChanged<ExportProgress>? onProgress,
  ) async {
    onProgress?.call(
      ExportProgress(completed: noteCount, total: noteCount, stage: 'zip'),
    );
    final archive = Archive();
    files.forEach(archive.add);
    final bytes = ZipEncoder().encodeBytes(archive);
    final file = File('${outputDirectory.path}/fox-export-${_stamp(now)}.zip');
    await file.writeAsBytes(bytes, flush: true);
    onProgress?.call(
      ExportProgress(completed: noteCount, total: noteCount, stage: 'done'),
    );
    return bytes;
  }

  /// One Markdown file per note, in a folder named after the note's folder.
  List<ArchiveFile> _markdownFiles(
    List<Note> notes,
    Map<String, String> folderNames,
    ValueChanged<ExportProgress>? onProgress,
  ) {
    final files = <ArchiveFile>[];
    final usedNames = <String>{};
    onProgress?.call(
      ExportProgress(completed: 0, total: notes.length, stage: 'markdown'),
    );

    for (var i = 0; i < notes.length; i++) {
      final note = notes[i];
      files.add(_markdownFile(note, folderNames[note.folderId], usedNames));
      if (i % 25 == 0 || i == notes.length - 1) {
        onProgress?.call(
          ExportProgress(
            completed: i + 1,
            total: notes.length,
            stage: 'markdown',
          ),
        );
      }
    }
    return files;
  }

  static ArchiveFile _markdownFile(
    Note note,
    String? folderName,
    Set<String> usedNames,
  ) {
    final directory = folderName == null
        ? 'markdown/Unfiled'
        : 'markdown/${_safeSegment(folderName)}';
    return ArchiveFile.string(
      _uniqueName(usedNames, directory, MarkdownCodec.safeFileName(note.title)),
      MarkdownCodec.noteToMarkdown(note, folderName: folderName),
    );
  }

  /// Adds a ` (2)`, ` (3)` suffix until two note titles stop colliding.
  static String _uniqueName(
      Set<String> usedNames, String directory, String base) {
    var candidate = '$directory/$base.md';
    var suffix = 2;
    while (!usedNames.add(candidate)) {
      candidate = '$directory/$base ($suffix).md';
      suffix++;
    }
    return candidate;
  }

  static String _stamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}${two(time.month)}${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}';
  }

  static String _safeSegment(String value) {
    final safe = MarkdownCodec.safeFileName(value, fallback: 'Unfiled');
    return safe;
  }

  static String _readme({
    required DateTime now,
    required int notes,
    required int folders,
  }) {
    return '''
Fox export
==========
Created: ${now.toUtc().toIso8601String()}
Notes: $notes
Folders: $folders

Contents
--------
fox-backup.json
  Full, versioned backup. Import this file in Fox to restore everything.
  schemaVersion ${FoxExportArchive.currentSchemaVersion}: format
  "fox-backup", exportedAt, appVersion, manifest counts, notes, folders
  and settings. Newer schema versions are refused by older app builds.

markdown/
  One Markdown file per note, grouped by folder ("Unfiled" when a note has
  no folder). Each file starts with YAML front matter: id, title, updatedAt,
  pinned, optional tags, color and folder. The body is rendered from the
  note's rich text. These files open in Obsidian, Finder or any editor
  without Fox.

Import
------
In Fox, open View options, choose Import, and pick fox-backup.json or a
.zip of this export. Notes are merged by id; folders are matched by name.
A local backup is written automatically before anything is imported.

Your data is yours: this export is a copy. The app's own data is untouched.
''';
  }
}

/// Exposed for tests that inspect the generated Markdown tree without a zip.
@visibleForTesting
String encodeEnvelope(FoxExportArchive archive) => archive.encode();

/// Exposed for tests that need the README text.
@visibleForTesting
String buildReadme(DateTime now, int notes, int folders) => FoxExporter._readme(
      now: now,
      notes: notes,
      folders: folders,
    );
