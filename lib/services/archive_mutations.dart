import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/repository_hive.dart';

/// The archive half of the note writes: a note leaves the main list but stays
/// stored, with its folder and timestamps untouched so it can come back.
///
/// Split from NotesMutations so neither write layer grows unbounded; the
/// owner passes in the active list operations it must keep in step.
class ArchiveMutations {
  ArchiveMutations({
    required this.repository,
    required this.liveNotes,
    required this.takeActive,
    required this.restoreActive,
    required this.folderExists,
    this.onChanged,
  });

  final NoteAndFolderRepository repository;

  /// Every live note, active and archived, for lookups by id.
  final Iterable<Note> Function() liveNotes;

  /// Removes the id from the active list and its index.
  final void Function(String id) takeActive;

  /// Puts the note back in the active list and its index.
  final void Function(Note note) restoreActive;

  final bool Function(String folderId) folderExists;

  final VoidCallback? onChanged;

  List<Note> _notes = [];

  List<Note> get notes => _notes;

  void load(List<Note> archived) => _notes = List<Note>.of(archived);

  Note? find(String id) => _notes.firstWhereOrNull((n) => n.id == id);

  Future<void> archive(String id) async {
    final note = liveNotes().firstWhereOrNull((n) => n.id == id);
    if (note == null || note.archivedAt != null) return;
    final archived = note.copyWith(archivedAt: DateTime.now());
    await repository.upsert(archived);
    takeActive(id);
    _notes = [archived, ..._notes];
    onChanged?.call();
  }

  Future<void> unarchive(String id) async {
    final note = find(id);
    if (note == null) return;
    // The folder may have been deleted while the note sat in the archive.
    final folder = note.folderId;
    final folderGone = folder != null && !folderExists(folder);
    final restored = note.copyWith(
      archivedAt: null,
      folderId: folderGone ? null : folder,
    );
    await repository.upsert(restored);
    _notes = _notes.where((n) => n.id != id).toList();
    restoreActive(restored);
    onChanged?.call();
  }

  /// Swaps an updated archived note in place, or appends it.
  void put(Note note) {
    final at = _notes.indexWhere((n) => n.id == note.id);
    if (at < 0) {
      _notes = [..._notes, note];
    } else {
      _notes[at] = note;
    }
  }

  /// Writes [note] to the list that owns it: this archive while it is
  /// archived, otherwise [putActive]. An archived note written straight into
  /// the main list would be a duplicate that outlives the preference.
  void putBack(Note note, void Function(Note note) putActive) {
    if (note.archivedAt != null) {
      put(note);
    } else {
      putActive(note);
    }
  }

  void remove(String id) => _notes = _notes.where((n) => n.id != id).toList();
}
