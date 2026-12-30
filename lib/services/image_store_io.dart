import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Stores note images in the app documents directory, keyed by paths relative
/// to it (the iOS container path changes between installs). An undone embed or
/// failed save leaves an orphan for [commitPending] and [sweep]; keep member
/// signatures in sync with `image_store_stub.dart`.
class ImageStore {
  ImageStore({String? rootPath}) : _rootPath = rootPath;

  static const attachmentsDirectory = 'attachments';
  static const _uuid = Uuid();

  String? _rootPath;

  /// Files copied by [save] that no stored note has claimed yet.
  final Set<String> _pending = {};

  String get _root {
    final root = _rootPath;
    if (root == null) {
      throw StateError('ImageStore.init() has not completed');
    }
    return root;
  }

  bool get isSupported => true;

  bool get isReady => _rootPath != null;

  Future<void> init() async {
    if (_rootPath != null) return;
    final directory = await getApplicationDocumentsDirectory();
    _rootPath = directory.path;
  }

  Future<Directory> _attachmentsDir() async {
    await init();
    final dir = Directory(p.join(_root, attachmentsDirectory));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copies the file into attachments and returns its relative Delta path.
  Future<String> save(String sourcePath) async {
    final dir = await _attachmentsDir();
    final extension = p.extension(sourcePath).toLowerCase();
    final name = '${_uuid.v4()}$extension';
    await File(sourcePath).copy(p.join(dir.path, name));
    final relativePath = p.join(attachmentsDirectory, name);
    _pending.add(relativePath);
    return relativePath;
  }

  File _fileFor(String relativePath) => File(p.join(_root, relativePath));

  bool _isAttachmentPath(String relativePath) {
    final normalized = p.normalize(relativePath);
    return p.isWithin(attachmentsDirectory, normalized) ||
        p.equals(attachmentsDirectory, normalized);
  }

  ImageProvider? imageProvider(String relativePath) {
    final root = _rootPath;
    if (root == null || relativePath.isEmpty) return null;
    // A Delta is editable text, so an embed can name any path. Only files
    // inside attachments/ may be rendered, never e.g. ../settings.hive.
    final normalized = p.normalize(relativePath);
    if (!_isAttachmentPath(normalized)) return null;
    return FileImage(File(p.join(root, normalized)));
  }

  /// Deletes pending files no longer referenced (an undone embed or failed save).
  Future<void> commitPending(Set<String> referenced) async {
    if (_pending.isEmpty) return;
    final orphans = _pending.difference(referenced);
    _pending.clear();
    for (final relativePath in orphans) {
      await _deleteAttachment(relativePath);
    }
  }

  /// Reads the given attachments for a backup, skipping missing or outside paths.
  Future<Map<String, List<int>>> readAttachments(
    Iterable<String> relativePaths,
  ) async {
    if (_rootPath == null) return <String, List<int>>{};
    final files = <String, List<int>>{};
    for (final relativePath in relativePaths.toSet()) {
      final normalized = p.normalize(relativePath);
      if (!_isAttachmentPath(normalized)) continue;
      final file = _fileFor(normalized);
      if (!file.existsSync()) continue;
      files[p.posix.joinAll(p.split(normalized))] = await file.readAsBytes();
    }
    return files;
  }

  /// Writes a backed-up attachment, ignoring paths outside attachments/.
  Future<void> restoreAttachment(String relativePath, List<int> bytes) async {
    final normalized = p.normalize(relativePath);
    if (!_isAttachmentPath(normalized)) return;
    await _attachmentsDir();
    final file = _fileFor(normalized);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  }

  /// Bytes and file count of the attachment store, for the settings readout.
  Future<({int bytes, int count})> usage() async {
    final root = _rootPath;
    if (root == null) return (bytes: 0, count: 0);
    final dir = Directory(p.join(root, attachmentsDirectory));
    if (!dir.existsSync()) return (bytes: 0, count: 0);
    var bytes = 0;
    var count = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      bytes += await entity.length();
      count++;
    }
    return (bytes: bytes, count: count);
  }

  Future<void> sweep(Set<String> referenced) async {
    final root = _rootPath;
    if (root == null) return;
    final dir = Directory(p.join(root, attachmentsDirectory));
    if (!dir.existsSync()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final relativePath =
          p.join(attachmentsDirectory, p.basename(entity.path));
      if (referenced.contains(relativePath)) continue;
      await _deleteAttachment(relativePath);
    }
  }

  /// Deletes the given paths no note references. Paths outside attachments/ and
  /// missing files are ignored, and a failed delete is swallowed.
  Future<void> deleteUnreferenced(
    Iterable<String> candidates, {
    Iterable<String> stillReferenced = const [],
  }) async {
    if (_rootPath == null) return;
    final referenced = stillReferenced.toSet();
    for (final relativePath in candidates.toSet()) {
      if (referenced.contains(relativePath)) continue;
      if (!_isAttachmentPath(relativePath)) continue;
      await _deleteAttachment(relativePath);
    }
  }

  Future<void> _deleteAttachment(String relativePath) async {
    if (!_isAttachmentPath(relativePath)) return;
    final file = _fileFor(relativePath);
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException catch (error) {
      debugPrint('Could not delete ${file.path}: $error');
    }
  }
}
