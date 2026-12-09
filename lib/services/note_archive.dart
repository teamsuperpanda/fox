import 'package:flutter/foundation.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/repository_hive.dart';

/// The archive and restore writes, kept apart from `NotesMutations` so each
/// write path stays a small unit.
class NoteArchive {
  NoteArchive({
    required NoteAndFolderRepository repo,
    required Note? Function(String id) find,
    required void Function(Note note) replace,
    this.onChanged,
  })  : _repo = repo,
        _find = find,
        _replace = replace;

  final NoteAndFolderRepository _repo;
  final Note? Function(String id) _find;

  /// Puts the updated note into the live list.
  final void Function(Note note) _replace;

  /// Called after an in-memory change, so the owner can refresh its view.
  final VoidCallback? onChanged;

  /// Archives a note so it leaves the main list but is not deleted.
  Future<void> archive(String id) async {
    final note = _find(id);
    if (note == null || note.isArchived) return;
    final archived = note.copyWith(archivedAt: DateTime.now());
    await _repo.upsert(archived);
    _replace(archived);
    onChanged?.call();
  }

  /// Moves an archived note back to the main list.
  Future<void> unarchive(String id) async {
    final note = _find(id);
    if (note == null || !note.isArchived) return;
    final restored = note.copyWith(archivedAt: null);
    await _repo.upsert(restored);
    _replace(restored);
    onChanged?.call();
  }
}
