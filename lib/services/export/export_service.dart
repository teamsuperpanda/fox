import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/markdown_codec.dart';
import 'package:package_info_plus/package_info_plus.dart';

const String exportFilePrefix = 'fox-export-';

Future<String> _installedAppVersion() async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version}+${info.buildNumber}';
}

/// Raised when an export cannot be written.
class ExportException implements Exception {
  const ExportException(this.message);

  final String message;

  @override
  String toString() => message;
}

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

@immutable
class ExportResult {
  const ExportResult({
    required this.archive,
    required this.noteCount,
    required this.folderCount,
    required this.bytes,
  });

  final File archive;
  final int noteCount;
  final int folderCount;

  /// Raw bytes of the archive, for encrypted export.
  final Uint8List bytes;
}

/// Builds the export zip: JSON envelope, Markdown tree and README.
class FoxExporter {
  FoxExporter({
    DateTime Function()? clock,
    Future<String> Function()? appVersion,
  })  : _clock = clock ?? DateTime.now,
        _appVersion = appVersion ?? _installedAppVersion;

  final DateTime Function() _clock;
  final Future<String> Function() _appVersion;

  /// Writes the zip into [outputDirectory], replacing any earlier export.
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
    final files = await _archiveFiles(
      notes: notes,
      folders: folders,
      settings: settings,
      appVersion: await _appVersion(),
      now: now,
      onProgress: onProgress,
    );
    final bytes =
        await _writeZip(files, outputDirectory, now, notes.length, onProgress);

    return ExportResult(
      archive: File('${outputDirectory.path}/${_fileName(now)}'),
      noteCount: notes.length,
      folderCount: folders.length,
      bytes: bytes,
    );
  }

  /// The JSON envelope, the Markdown tree and the README, in zip order.
  Future<List<ArchiveFile>> _archiveFiles({
    required List<Note> notes,
    required List<Folder> folders,
    required Settings settings,
    required String appVersion,
    required DateTime now,
    ValueChanged<ExportProgress>? onProgress,
  }) async {
    final envelope = FoxExportArchive(
      exportedAt: now,
      appVersion: appVersion,
      notes: notes,
      folders: folders,
      settings: settings,
    );
    return <ArchiveFile>[
      ArchiveFile.string(FoxExportArchive.jsonFileName, envelope.encode()),
      ...await _markdownFiles(notes, folders, onProgress),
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
    await Future<void>.delayed(Duration.zero);
    final archive = Archive();
    files.forEach(archive.add);
    final bytes = ZipEncoder().encodeBytes(archive);
    final file = File('${outputDirectory.path}/${_fileName(now)}');
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    _deleteOldExports(outputDirectory, keep: _fileName(now));
    await temp.rename(file.path);
    onProgress?.call(
      ExportProgress(completed: noteCount, total: noteCount, stage: 'done'),
    );
    return bytes;
  }

  /// Removes earlier exports so repeated exports do not pile up copies.
  static void _deleteOldExports(Directory directory, {required String keep}) {
    for (final entity in directory.listSync()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name == keep) continue;
      if (!name.startsWith(exportFilePrefix) || !name.endsWith('.zip')) {
        continue;
      }
      entity.deleteSync();
    }
  }

  static String _fileName(DateTime time) =>
      '$exportFilePrefix${_stamp(time)}.zip';

  Future<List<ArchiveFile>> _markdownFiles(
    List<Note> notes,
    List<Folder> folders,
    ValueChanged<ExportProgress>? onProgress,
  ) async {
    final entries = MarkdownCodec.noteFiles(notes, folders);
    final files = <ArchiveFile>[];
    onProgress?.call(
      ExportProgress(completed: 0, total: entries.length, stage: 'markdown'),
    );
    for (var i = 0; i < entries.length; i++) {
      files.add(ArchiveFile.string(entries[i].path, entries[i].markdown));
      if (i % 25 == 0 || i == entries.length - 1) {
        onProgress?.call(
          ExportProgress(
            completed: i + 1,
            total: entries.length,
            stage: 'markdown',
          ),
        );
        // Yield so the progress callback can paint instead of the whole
        // export finishing on one UI-isolate turn.
        await Future<void>.delayed(Duration.zero);
      }
    }
    return files;
  }

  static String _stamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}${two(time.month)}${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}';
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
  Full, versioned backup. It holds every note, folder and setting.
  schemaVersion ${FoxExportArchive.currentSchemaVersion}: format
  "fox-backup", exportedAt, appVersion, manifest counts, notes, folders
  and settings. Newer schema versions are refused by older app builds.

markdown/
  One Markdown file per note, grouped by folder ("Unfiled" when a note has
  no folder). Each file starts with YAML front matter: id, title, updatedAt,
  pinned, optional tags, color and folder. The body is rendered from the
  note's rich text. These files open in Obsidian, Finder or any editor
  without Fox.

Your data is yours: this export is a copy. The app's own data is untouched.
Fox cannot import a backup yet, so keep this zip somewhere safe.
''';
  }
}
