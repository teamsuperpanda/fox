import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/export_encryption.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/repository_hive.dart';

/// PBKDF2 is CPU-bound, so it runs off the UI isolate.
Future<Uint8List> _unseal(Map<String, Object?> job) {
  return ExportEncryption.unseal(
    job['container']! as List<int>,
    job['passphrase']! as String,
  );
}

Future<Map<String, Object?>> _zipContents(List<int> zip) async {
  final archive = ZipDecoder().decodeBytes(zip);
  final entry = archive.findFile(FoxExportArchive.jsonFileName);
  if (entry == null) {
    throw const ExportFormatException(
      'This zip has no fox-backup.json inside it.',
    );
  }
  final attachments = <String, List<int>>{};
  const prefix = '${ImageStore.attachmentsDirectory}/';
  for (final file in archive.files) {
    if (!file.isFile || !file.name.startsWith(prefix)) continue;
    attachments[file.name] = List<int>.from(file.content);
  }
  return <String, Object?>{
    'source': utf8.decode(entry.content),
    'attachments': attachments,
  };
}

/// Counts and the backup path produced by one import.
@immutable
class ImportResult {
  const ImportResult({
    required this.addedNotes,
    required this.updatedNotes,
    required this.skippedNotes,
    required this.addedFolders,
    required this.backup,
  });

  final int addedNotes;
  final int updatedNotes;
  final int skippedNotes;
  final int addedFolders;

  /// The backup written before any note or folder was changed.
  final File backup;
}

/// Merges a Fox List export into the current library without duplicating notes.
///
/// An existing id wins unless the imported note has a newer `updatedAt`; when
/// only the archive state differs, just that flag is applied, since archiving
/// leaves `updatedAt` alone. A trashed note is never overwritten.
/// Folders are matched by id first, then by name case-insensitively, and a
/// pre-import backup is always written before the first write.
class FoxImporter {
  FoxImporter({
    required NoteAndFolderRepository repository,
    required Directory backupDirectory,
    ImageStore? imageStore,
    Settings Function()? settings,
    DateTime Function()? clock,
  })  : _repository = repository,
        _backupDirectory = backupDirectory,
        _imageStore = imageStore,
        _settings = settings ?? Settings.new,
        _clock = clock ?? DateTime.now;

  final NoteAndFolderRepository _repository;
  final Directory _backupDirectory;
  final ImageStore? _imageStore;
  final Settings Function() _settings;
  final DateTime Function() _clock;

  /// Reads a plain zip, a `.foxenc` container or bare JSON. Everything is
  /// decoded before any write, so a wrong passphrase changes nothing.
  Future<ImportResult> importBytes(List<int> bytes,
      {String? passphrase}) async {
    var payload = bytes;
    if (ExportEncryption.isEncrypted(bytes)) {
      final pass = passphrase;
      if (pass == null || pass.isEmpty) {
        throw const ExportDecryptionException(
          'This backup is encrypted. Enter its passphrase to open it.',
        );
      }
      payload = await compute(
        _unseal,
        <String, Object?>{'container': bytes, 'passphrase': pass},
      );
    }
    if (!_looksLikeZip(payload)) {
      return await importJson(utf8.decode(payload));
    }
    final contents = await compute(_zipContents, payload);
    final archive = FoxExportArchive.decode(contents['source']! as String);
    return await importArchive(
      archive,
      attachments: contents['attachments']! as Map<String, List<int>>,
    );
  }

  static bool _looksLikeZip(List<int> bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;
  }

  /// Decodes [source] first, so a bad or newer envelope writes nothing.
  Future<ImportResult> importJson(String source) {
    final FoxExportArchive archive;
    try {
      archive = FoxExportArchive.decode(source);
    } on ExportFormatException catch (error) {
      return Future.error(error);
    }
    return importArchive(archive);
  }

  Future<ImportResult> importArchive(
    FoxExportArchive archive, {
    Map<String, List<int>> attachments = const {},
  }) async {
    final existingNotes = await _repository.getAll();
    final existingFolders = await _repository.getAllFolders();
    final backup = await _writeBackup(existingNotes, existingFolders);

    final folders = _resolveFolders(existingFolders, archive.folders);
    final notes = _mergeNotes(existingNotes, archive.notes, folders.idMap);

    for (final folder in folders.toCreate) {
      await _repository.upsertFolder(folder);
    }
    await _repository.upsertAll(notes.toWrite);
    final imageStore = _imageStore;
    if (imageStore != null) {
      for (final entry in attachments.entries) {
        await imageStore.restoreAttachment(entry.key, entry.value);
      }
    }

    return ImportResult(
      addedNotes: notes.added,
      updatedNotes: notes.updated,
      skippedNotes: notes.skipped,
      addedFolders: folders.toCreate.length,
      backup: backup,
    );
  }

  ({Map<String, String> idMap, List<Folder> toCreate}) _resolveFolders(
    List<Folder> existing,
    List<Folder> imported,
  ) {
    final byId = {for (final folder in existing) folder.id: folder};
    final byName = {
      for (final folder in existing) folder.name.toLowerCase(): folder,
    };
    final idMap = <String, String>{};
    final toCreate = <Folder>[];
    for (final folder in imported) {
      final match = byId[folder.id] ?? byName[folder.name.toLowerCase()];
      if (match != null) {
        idMap[folder.id] = match.id;
        continue;
      }
      idMap[folder.id] = folder.id;
      toCreate.add(folder);
    }
    return (
      idMap: idMap,
      toCreate: [
        for (final folder in toCreate)
          folder.copyWith(parentId: idMap[folder.parentId]),
      ],
    );
  }

  ({List<Note> toWrite, int added, int updated, int skipped}) _mergeNotes(
    List<Note> existing,
    List<Note> imported,
    Map<String, String> folderIds,
  ) {
    final byId = {for (final note in existing) note.id: note};
    final toWrite = <Note>[];
    var added = 0;
    var updated = 0;
    var skipped = 0;
    for (final note in imported) {
      final merged = note.folderId == null
          ? note
          : note.copyWith(folderId: folderIds[note.folderId] ?? note.folderId);
      final current = byId[note.id];
      if (current == null) {
        toWrite.add(merged);
        added++;
      } else if (current.deletedAt != null) {
        // A trashed note is a later, deliberate removal: an import must never
        // resurrect it.
        skipped++;
      } else if (merged.updatedAt.isAfter(current.updatedAt)) {
        toWrite.add(merged);
        updated++;
      } else if (_archiveChanged(merged, current)) {
        // Archiving does not bump updatedAt, so the stored copy may be the
        // newer one. Keep its body and change only the archive flag.
        toWrite.add(current.copyWith(archivedAt: merged.archivedAt));
        updated++;
      } else {
        skipped++;
      }
    }
    return (toWrite: toWrite, added: added, updated: updated, skipped: skipped);
  }

  /// Whether the imported note and the stored one disagree on being archived.
  /// Archiving does not bump `updatedAt`, so an import over a note archived in
  /// the other direction would otherwise be skipped and the flag lost. Only
  /// presence counts, never the timestamp: two archive times always differ,
  /// and that must not replace a stored body with a stale imported one.
  static bool _archiveChanged(Note a, Note b) =>
      (a.archivedAt == null) != (b.archivedAt == null);

  Future<File> _writeBackup(List<Note> notes, List<Folder> folders) async {
    final now = _clock();
    if (!_backupDirectory.existsSync()) {
      await _backupDirectory.create(recursive: true);
    }
    final envelope = FoxExportArchive(
      exportedAt: now,
      appVersion: 'pre-import',
      notes: notes,
      folders: folders,
      settings: _settings(),
    );
    final file = File(
      '${_backupDirectory.path}/fox-backup-pre-import-${_stamp(now)}.json',
    );
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(envelope.encode(), flush: true);
    await temp.rename(file.path);
    return file;
  }

  static String _stamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}${two(time.month)}${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}';
  }
}
