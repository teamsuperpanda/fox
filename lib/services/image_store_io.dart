import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Stores note images inside the app documents directory.
///
/// The Quill Delta holds the path relative to the documents directory (for
/// example `attachments/0f2a.jpg`) rather than an absolute path, because the
/// iOS container path changes between installs and updates. Files are copied
/// in once, never read from the picker's temporary location afterwards.
///
/// A file saved here is not necessarily referenced by a note yet: the editor
/// may save it and the user may undo the embed before the first autosave, or
/// the save may fail. [commitPending] and [sweep] remove those orphans.
///
/// This file and `image_store_stub.dart` must keep identical member
/// signatures; the stub is what the analyzer sees for the web target.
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

  /// Resolves the documents directory once. Safe to call more than once.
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

  /// Copies [sourcePath] into the attachments directory and returns the
  /// relative path to store in the Delta.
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

  /// Claims the files passed to [save]. Any pending file not in [referenced]
  /// was picked and then undone before a save, or belonged to a failed save,
  /// so it is deleted. Files that are referenced become permanent until they
  /// fall out of the notes index.
  Future<void> commitPending(Set<String> referenced) async {
    if (_pending.isEmpty) return;
    final orphans = _pending.difference(referenced);
    _pending.clear();
    for (final relativePath in orphans) {
      await _deleteAttachment(relativePath);
    }
  }

  /// Deletes files in attachments/ that [referenced] does not mention. Run at
  /// startup to clear orphans left by an undo or a failed save in an earlier
  /// session, and after undo history is dropped.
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

  /// Deletes stored images that no note references any more. Paths outside
  /// the attachments directory are ignored, and a missing file is not an
  /// error. Failures deleting a single file are swallowed: losing a cleanup
  /// is better than failing the note operation that triggered it.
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
