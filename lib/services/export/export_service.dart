import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/export_encryption.dart';
import 'package:fox/services/export/markdown_codec.dart';
import 'package:fox/services/image_store.dart';
import 'package:package_info_plus/package_info_plus.dart';

const String exportFilePrefix = 'fox-export-';

Future<String> _installedAppVersion() async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version}+${info.buildNumber}';
}

/// Zips and, with a passphrase, seals. On a worker isolate: both are CPU-bound.
Future<Uint8List> _encodeExport(Map<String, Object?> job) async {
  final archive = Archive();
  for (final entry in job['files']! as List<Map<String, Object?>>) {
    archive.addFile(
      ArchiveFile.bytes(entry['name']! as String, entry['bytes']! as List<int>),
    );
  }
  final zip = ZipEncoder().encodeBytes(archive);
  final passphrase = job['passphrase'] as String?;
  if (passphrase == null) return zip;
  return await ExportEncryption.seal(
    zip,
    passphrase,
    iterations: job['iterations']! as int,
  );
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
    required this.encrypted,
  });

  final File archive;
  final int noteCount;
  final int folderCount;

  final Uint8List bytes;

  final bool encrypted;
}

/// Builds the export zip: JSON envelope, Markdown tree and README.
class FoxExporter {
  FoxExporter({
    DateTime Function()? clock,
    Future<String> Function()? appVersion,
    ImageStore? imageStore,
    this.iterations = ExportEncryption.defaultIterations,
  })  : _clock = clock ?? DateTime.now,
        _appVersion = appVersion ?? _installedAppVersion,
        _imageStore = imageStore;

  final DateTime Function() _clock;
  final Future<String> Function() _appVersion;
  final ImageStore? _imageStore;

  /// PBKDF2 work factor stamped into an encrypted export's header.
  final int iterations;

  /// Writes the zip, or a sealed copy when [passphrase] is set.
  Future<ExportResult> export({
    required List<Note> notes,
    required List<Folder> folders,
    required Settings settings,
    required Directory outputDirectory,
    String? passphrase,
    ValueChanged<ExportProgress>? onProgress,
  }) async {
    if (!outputDirectory.existsSync()) {
      await outputDirectory.create(recursive: true);
    }
    final encrypted = passphrase != null;
    final now = _clock();
    final files = await _archiveFiles(
      notes: notes,
      folders: folders,
      settings: settings,
      appVersion: await _appVersion(),
      now: now,
      onProgress: onProgress,
    );
    final bytes = await _writeArchive(
      files,
      outputDirectory,
      now,
      notes.length,
      onProgress,
      passphrase: passphrase,
    );

    return ExportResult(
      archive: File('${outputDirectory.path}/${_fileName(now, encrypted)}'),
      noteCount: notes.length,
      folderCount: folders.length,
      bytes: bytes,
      encrypted: encrypted,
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
      ...await _attachmentFiles(notes),
      ArchiveFile.string(
        'README.txt',
        _readme(now: now, notes: notes.length, folders: folders.length),
      ),
    ];
  }

  Future<List<ArchiveFile>> _attachmentFiles(List<Note> notes) async {
    final store = _imageStore;
    if (store == null) return const [];
    final paths = {
      for (final note in notes) ...note.embeddedImagePaths,
    };
    if (paths.isEmpty) return const [];
    final files = await store.readAttachments(paths);
    return [
      for (final entry in files.entries)
        ArchiveFile.bytes(entry.key, entry.value),
    ];
  }

  Future<Uint8List> _writeArchive(
    List<ArchiveFile> files,
    Directory outputDirectory,
    DateTime now,
    int noteCount,
    ValueChanged<ExportProgress>? onProgress, {
    String? passphrase,
  }) async {
    final encrypted = passphrase != null;
    onProgress?.call(
      ExportProgress(
        completed: noteCount,
        total: noteCount,
        stage: encrypted ? 'encrypt' : 'zip',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    final bytes = await compute(_encodeExport, _job(files, passphrase));
    await _writeAtomically(
      outputDirectory,
      _fileName(now, encrypted),
      bytes,
    );
    onProgress?.call(
      ExportProgress(completed: noteCount, total: noteCount, stage: 'done'),
    );
    return bytes;
  }

  Map<String, Object?> _job(List<ArchiveFile> files, String? passphrase) {
    return <String, Object?>{
      'files': <Map<String, Object?>>[
        for (final file in files)
          <String, Object?>{'name': file.name, 'bytes': file.content},
      ],
      'passphrase': passphrase,
      'iterations': iterations,
    };
  }

  /// A temporary name plus a rename, so a failed write leaves no partial file.
  static Future<void> _writeAtomically(
    Directory directory,
    String name,
    Uint8List bytes,
  ) async {
    final file = File('${directory.path}/$name');
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    _deleteOldExports(directory, keep: name);
    await temp.rename(file.path);
  }

  static void _deleteOldExports(Directory directory, {required String keep}) {
    for (final entity in directory.listSync()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name == keep) continue;
      if (!name.startsWith(exportFilePrefix)) continue;
      if (!name.endsWith('.zip') && !name.endsWith('.foxenc')) continue;
      entity.deleteSync();
    }
  }

  static String _fileName(DateTime time, bool encrypted) =>
      '$exportFilePrefix${_stamp(time)}.${encrypted ? 'foxenc' : 'zip'}';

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
        // Yield so the progress callback can paint between notes.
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
Fox List export
===============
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
  without Fox List.

attachments/
  Image files embedded in notes, under the same relative paths the notes
  use. Import restores them alongside the note records.

Your data is yours: this export is a copy. The app's own data is untouched.
Import fox-backup.json from Settings > Data to merge this backup into Fox List.
''';
  }
}
