import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_content.dart';
import 'package:fox/services/archive_mutations.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/folder_mutations.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/standalone_tags.dart';
import 'package:fox/services/view_preferences.dart';
import 'package:uuid/uuid.dart';

/// Sentinel for a nullable argument that was not passed to `addOrUpdate`.
const Object _keepRemindAt = Object();

DateTime? _resolveRemindAt(Object? remindAt, Note? existing) {
  if (identical(remindAt, _keepRemindAt)) return existing?.remindAt;
  return remindAt as DateTime?;
}

/// Owner of every write to the stored notes, and the entry point to the folder
/// writes in [FolderMutations].
///
/// Keeps the live lists, the undo stacks and the attachment reference counts,
/// and calls [onChanged] once a change has landed in memory so the owner can
/// rebuild the visible list. It never notifies listeners itself.
class NotesMutations {
  NotesMutations(
    this._repo, {
    ViewPreferences? preferences,
    SettingsService? settingsRepository,
    ImageStore? imageStore,
    this.onChanged,
  })  : preferences = preferences ?? ViewPreferences(SettingsService()),
        _settingsRepository = settingsRepository ?? SettingsService(),
        imageStore = imageStore ?? ImageStore();

  final NoteAndFolderRepository _repo;

  final SettingsService _settingsRepository;

  /// View state a mutation has to keep in step: the selected folder, its sort
  /// override and the selected tag.
  final ViewPreferences preferences;

  /// Local image storage, shared with the editor so deletes can clean up files.
  final ImageStore imageStore;

  /// Called after an in-memory change, so the owner can refresh its view.
  final VoidCallback? onChanged;

  static const Uuid _uuid = Uuid();
  static const int _maxUndoDepth = 20;

  /// The live, unfiltered notes. Treat as read-only.
  List<Note> get notes => _notes;
  List<Note> _notes = [];

  /// Note id to position in [_notes]. A whole-list write goes through
  /// [_replaceNotes] so the index never drifts; a single note is updated in
  /// place, which keeps lookup, pinning and editing O(1).
  final Map<String, int> _noteIndex = {};

  /// The folder writes, which own the live folder list and their undo slot.
  late final FolderMutations folderWrites = FolderMutations(
    repository: _repo,
    preferences: preferences,
    notes: () => _notes,
    replaceNotes: _replaceNotes,
    onChanged: () => onChanged?.call(),
  );

  /// The live folders. Treat as read-only.
  List<Folder> get folders => folderWrites.folders;

  /// Notes and folders skipped because Hive could not decode them.
  int get unreadableRecords => _repo.unreadableRecords;

  /// Live (or undoable) reference count per attachment path, kept incrementally.
  final Map<String, int> _imageRefCounts = {};

  Set<String> get referencedImages => _imageRefCounts.keys.toSet();

  List<Note> _trashedNotes = [];

  List<Note> get trash => _trashedNotes;

  /// Notes hidden from the main list that have not been deleted.
  List<Note> get archived => archiveWrites.notes;

  /// The archive writes, which own the live archived list.
  late final ArchiveMutations archiveWrites = ArchiveMutations(
    repository: _repo,
    liveNotes: () => [..._notes, ...archiveWrites.notes],
    takeActive: (id) {
      _notes.removeWhere((n) => n.id == id);
      _reindexNotes(_noteIndex, _notes);
    },
    restoreActive: (note) => _putNote(_notes, _noteIndex, note),
    folderExists: (id) => folders.any((f) => f.id == id),
    onChanged: () => onChanged?.call(),
  );

  final List<String> _undoStack = [];

  final Set<String> _restoring = {};

  Note? get lastRemovedNote {
    for (final id in _undoStack.reversed) {
      final note = _trashedNotes.firstWhereOrNull((n) => n.id == id);
      if (note != null) return note;
    }
    return null;
  }

  NoteMove? _lastMove;

  bool get canUndoMove => _lastMove != null;

  _TagRename? _lastTagRename;

  final StandaloneTags _standaloneTags = StandaloneTags();

  /// Standalone tag names, merged into the controller's tag counts.
  Set<String> get standaloneTags => _standaloneTags.values;

  /// Reloads every note and folder and rebuilds the attachment index.
  Future<void> load() async {
    await _repo.init();
    final all = List<Note>.of(await _repo.getAll());
    await _purgeExpired(_repo, all);
    _replaceNotes(
      all.where((n) => n.deletedAt == null && n.archivedAt == null).toList(),
    );
    archiveWrites.load(
      all.where((n) => n.deletedAt == null && n.archivedAt != null).toList(),
    );
    _trashedNotes = all.where((n) => n.deletedAt != null).toList()
      ..sort((a, b) => (b.deletedAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(a.deletedAt?.millisecondsSinceEpoch ?? 0));
    await folderWrites.load();
    _standaloneTags.replace(
      _settingsRepository.settings.standaloneTags.toSet(),
    );
    _imageRefCounts.clear();
    _notes.forEach(_index);
    _trashedNotes.forEach(_index);
    archiveWrites.notes.forEach(_index);
  }

  Note? find(String id) {
    final index = _noteIndex[id];
    if (index != null) return _notes[index];
    return archiveWrites.find(id);
  }

  /// Replaces the whole note list and rebuilds the id index once.
  ///
  /// An archived note is put back in the archive list instead, so a sweep that
  /// covers both halves of the store cannot duplicate one into the active list.
  void _replaceNotes(List<Note> notes) {
    final active = <Note>[];
    for (final note in notes) {
      if (note.archivedAt != null) {
        archiveWrites.put(note);
      } else {
        active.add(note);
      }
    }
    _notes = active;
    _reindexNotes(_noteIndex, _notes);
  }

  void _index(Note note, {int delta = 1}) {
    for (final path in note.embeddedImagePaths) {
      final next = (_imageRefCounts[path] ?? 0) + delta;
      if (next <= 0) {
        _imageRefCounts.remove(path);
      } else {
        _imageRefCounts[path] = next;
      }
    }
  }

  Future<Note> addOrUpdate({
    required String title,
    required NoteContent content,
    String? id,
    bool pinned = false,
    List<String> tags = const [],
    String? folderId,
    String? color,
    Object? remindAt = _keepRemindAt,
  }) async {
    final existing = id == null ? null : find(id);
    final trimmedTitle = _validatedTitle(title, content, existing);
    _validateTags(tags, existing);

    final note = Note(
      id: id ?? _uuid.v4(),
      title: trimmedTitle,
      content: content.deltaJson,
      pinned: pinned,
      updatedAt: DateTime.now(),
      tags: tags,
      folderId: folderId,
      color: color,
      archivedAt: existing?.archivedAt,
      remindAt: _resolveRemindAt(remindAt, existing),
    );
    final previous = existing;
    await _repo.upsert(note);
    await _saveIndexed(this, note, previous);
    return note;
  }

  Future<void> setPinned(String id, bool pinned) async {
    final note = find(id);
    if (note == null) return;
    final updated = note.copyWith(pinned: pinned, updatedAt: DateTime.now());
    await _repo.upsert(updated);
    archiveWrites.putBack(
        updated, (note) => _putNote(_notes, _noteIndex, note));
    onChanged?.call();
  }

  Future<void> remove(String id) async {
    final note = find(id);
    if (note == null) return;
    final trashed = note.copyWith(deletedAt: DateTime.now(), archivedAt: null);
    await _repo.upsert(trashed);
    _lastTagRename = null;
    // Stored records without a unique id can share one, so drop every match
    // rather than leaving a duplicate behind in the index.
    _notes.removeWhere((n) => n.id == id);
    archiveWrites.remove(id);
    _reindexNotes(_noteIndex, _notes);
    _trashedNotes = [trashed, ..._trashedNotes];
    _undoStack
      ..remove(id)
      ..add(id);
    if (_undoStack.length > _maxUndoDepth) {
      _undoStack.removeRange(0, _undoStack.length - _maxUndoDepth);
    }
    onChanged?.call();
  }

  /// Restores the newest delete still in the trash, skipping purged ids.
  Future<void> undoRemove() async {
    while (_undoStack.isNotEmpty) {
      final id = _undoStack.last;
      if (!_trashedNotes.any((n) => n.id == id)) {
        _undoStack.removeLast();
        continue;
      }
      await restore(id);
      return;
    }
  }

  Future<void> restore(String id) async {
    final note = _trashedNotes.firstWhereOrNull((n) => n.id == id);
    if (note == null) return;
    if (!_restoring.add(id)) return;
    try {
      // The folder may have been deleted while the note sat in the trash.
      final folder = note.folderId;
      final folderGone = folder != null && !folders.any((f) => f.id == folder);
      final restored = note.copyWith(
        deletedAt: null,
        folderId: folderGone ? null : folder,
      );
      await _repo.upsert(restored);
      // A delete-forever confirmed during the write wins; the row it removed
      // must not come back.
      if (!_trashedNotes.any((n) => n.id == id)) {
        await _repo.delete(id);
        return;
      }
      _undoStack.remove(id);
      _trashedNotes = _trashedNotes.where((n) => n.id != id).toList();
      _putNote(_notes, _noteIndex, restored);
      onChanged?.call();
    } finally {
      _restoring.remove(id);
    }
  }

  /// Permanently deletes a trashed note or draft and frees its images.
  Future<void> deleteNow(String id) async {
    final note = _trashedNotes.firstWhereOrNull((n) => n.id == id) ?? find(id);
    if (note == null) return;
    await _hardDelete(note);
    _lastTagRename = null;
    onChanged?.call();
  }

  Future<void> _hardDelete(Note note) async {
    await _repo.delete(note.id);
    _undoStack.remove(note.id);
    _trashedNotes = _trashedNotes.where((n) => n.id != note.id).toList();
    _notes.removeWhere((n) => n.id == note.id);
    archiveWrites.remove(note.id);
    _reindexNotes(_noteIndex, _notes);
    _index(note, delta: -1);
    await imageStore.deleteUnreferenced(
      note.embeddedImagePaths,
      stillReferenced: referencedImages,
    );
  }

  /// Files a note into [folderId], or unfiles it when [folderId] is null.
  ///
  /// Returns the move so the caller can undo this exact move later; a stale
  /// snackbar must not revert whatever happened most recently.
  Future<NoteMove?> moveToFolder(String noteId, String? folderId) async {
    final note = find(noteId);
    if (note == null || note.folderId == folderId) return null;
    final updated = note.copyWith(
      folderId: folderId,
      updatedAt: DateTime.now(),
    );
    await _repo.upsert(updated);
    final move = NoteMove(
      noteId: note.id,
      fromFolderId: note.folderId,
      toFolderId: folderId,
      fromUpdatedAt: note.updatedAt,
    );
    _lastMove = move;
    archiveWrites.putBack(
        updated, (note) => _putNote(_notes, _noteIndex, note));
    onChanged?.call();
    return move;
  }

  /// Puts [move] back in its previous folder and position. When no move is
  /// given, undoes the most recent one.
  Future<void> undoMove([NoteMove? move]) async {
    final target = move ?? _lastMove;
    if (target == null) return;
    final note = find(target.noteId);
    // A newer move owns the note now: this stale snackbar must do nothing.
    if (note != null && note.folderId == target.toFolderId) {
      // The source folder may have been deleted while the snackbar was up.
      final fromFolderId = target.fromFolderId != null &&
              !folderWrites.folders.any((f) => f.id == target.fromFolderId)
          ? null
          : target.fromFolderId;
      final restored = note.copyWith(
        folderId: fromFolderId,
        updatedAt: target.fromUpdatedAt,
      );
      await _repo.upsert(restored);
      archiveWrites.putBack(
          restored, (note) => _putNote(_notes, _noteIndex, note));
    }
    if (identical(_lastMove, target)) _lastMove = null;
    onChanged?.call();
  }

  /// Adds a standalone tag that no note carries yet, so it is available for
  /// future notes. Returns false when it is empty or already exists. Throws
  /// [ArgumentError] when [tag] exceeds the tag length limit.
  Future<bool> addTag(String tag) async {
    final target = normalizeTag(tag);
    if (target.isEmpty) return false;
    _checkLength(target, AppConstants.maxTagLength, 'Tag');
    if (_standaloneTags.contains(target) ||
        [..._notes, ...archiveWrites.notes]
            .any((note) => note.tags.contains(target))) {
      return false;
    }
    final rename = _lastTagRename;
    final addedToRename =
        rename != null && !rename.previousStandalone.contains(target);
    _standaloneTags.add(target);
    if (addedToRename) rename.previousStandalone.add(target);
    try {
      await _saveStandaloneTags(_settingsRepository, _standaloneTags.values);
    } catch (e) {
      _standaloneTags.remove(target);
      if (addedToRename) rename.previousStandalone.remove(target);
      rethrow;
    }
    onChanged?.call();
    return true;
  }

  /// Renames [from] to [to] across every note that carries it and any
  /// standalone tag. Notes that already have [to] are merged rather than
  /// duplicated. Returns whether anything actually changed, so callers only
  /// offer undo after a real rename.
  Future<bool> renameTag(String from, String to) async {
    final source = normalizeTag(from);
    final target = normalizeTag(to);
    if (source.isEmpty || target.isEmpty || source == target) return false;
    _checkLength(target, AppConstants.maxTagLength, 'Tag');

    final previousStandalone = _standaloneTags.snapshot();
    final updatedStandalone = _standaloneTags.withRename(source, target);
    final standaloneRenamed = previousStandalone.contains(source);

    // Both halves of the store: a tag on an archived note must rename too, or
    // restoring the note brings the old name back.
    final live = [..._notes, ...archiveWrites.notes];
    final previous = <Note>[];
    final updated = <Note>[];
    for (final note in live) {
      final retagged = _retag(note, source, target);
      if (retagged == null) continue;
      previous.add(note);
      updated.add(retagged);
    }
    if (updated.isEmpty && !standaloneRenamed) return false;

    // A target tag that a note now carries needs no standalone entry; keeping
    // one would leave a phantom zero-count tag once the note drops it.
    if (updatedStandalone.contains(target) &&
        (updated.isNotEmpty ||
            live.any((note) => note.tags.contains(target)))) {
      updatedStandalone.remove(target);
    }

    if (updated.isNotEmpty) {
      await _repo.upsertAll(updated);
      _replaceNotes(_withNotesReplaced(live, updated));
    }
    if (!setEquals(previousStandalone, updatedStandalone)) {
      _standaloneTags.replace(updatedStandalone);
      try {
        await _saveStandaloneTags(_settingsRepository, _standaloneTags.values);
      } catch (e) {
        _standaloneTags.replace(previousStandalone);
        rethrow;
      }
    }
    _lastTagRename = _TagRename(
      previous: previous,
      previousSelectedTag: preferences.selectedTag,
      previousStandalone: previousStandalone,
    );
    if (preferences.selectedTag == source) preferences.selectTag(target);
    onChanged?.call();
    return true;
  }

  /// Reverses the last [renameTag], putting every affected note back.
  Future<void> undoRenameTag() async {
    final rename = _lastTagRename;
    if (rename == null) return;
    if (rename.previous.isNotEmpty) {
      await _repo.upsertAll(rename.previous);
      _replaceNotes(
        _withNotesReplaced(
            [..._notes, ...archiveWrites.notes], rename.previous),
      );
    }
    final currentStandalone = _standaloneTags.snapshot();
    _standaloneTags.replace(rename.previousStandalone);
    try {
      await _saveStandaloneTags(_settingsRepository, _standaloneTags.values);
    } catch (e) {
      _standaloneTags.replace(currentStandalone);
      rethrow;
    }
    preferences.selectTag(rename.previousSelectedTag);
    if (identical(_lastTagRename, rename)) _lastTagRename = null;
    onChanged?.call();
  }

  /// Removes [tag] from every note and from the standalone tags. The notes
  /// themselves are kept.
  Future<void> deleteTag(String tag) async {
    final target = normalizeTag(tag);
    if (target.isEmpty) return;

    final standaloneRemoved = _standaloneTags.contains(target);
    final live = [..._notes, ...archiveWrites.notes];
    final updated = <Note>[];
    for (final note in live) {
      if (!note.tags.contains(target)) continue;
      updated.add(_withoutTag(note, target));
    }
    if (updated.isEmpty && !standaloneRemoved) return;

    if (updated.isNotEmpty) {
      await _repo.upsertAll(updated);
      _replaceNotes(_withNotesReplaced(live, updated));
    }
    if (standaloneRemoved) {
      _standaloneTags.remove(target);
      try {
        await _saveStandaloneTags(_settingsRepository, _standaloneTags.values);
      } catch (e) {
        _standaloneTags.add(target);
        rethrow;
      }
    }
    _lastTagRename = null;
    if (preferences.selectedTag == target) preferences.selectTag(null);
    onChanged?.call();
  }
}

/// Replaces the persisted standalone tags list in one settings write.
Future<void> _saveStandaloneTags(
  SettingsService settings,
  Iterable<String> tags,
) =>
    settings.save(
      settings.settings.copyWith(standaloneTags: tags.toList()..sort()),
    );

/// Purges trash older than [Note.trashRetention] before images are indexed.
Future<void> _purgeExpired(NoteAndFolderRepository repo, List<Note> all) async {
  final cutoff = DateTime.now().subtract(Note.trashRetention);
  final expired =
      all.where((n) => n.deletedAt?.isBefore(cutoff) ?? false).toList();
  if (expired.isEmpty) return;
  final ids = expired.map((n) => n.id).toSet();
  for (final id in ids) {
    await repo.delete(id);
  }
  all.removeWhere((n) => ids.contains(n.id));
}

/// Snapshot of a note move, kept so the move can be undone from the snackbar.
class NoteMove {
  const NoteMove({
    required this.noteId,
    required this.fromFolderId,
    required this.toFolderId,
    required this.fromUpdatedAt,
  });

  final String noteId;
  final String? fromFolderId;
  final String? toFolderId;
  final DateTime fromUpdatedAt;
}

class _TagRename {
  _TagRename({
    required this.previous,
    required this.previousSelectedTag,
    required this.previousStandalone,
  });

  final List<Note> previous;
  final String? previousSelectedTag;
  final Set<String> previousStandalone;
}

/// Grapheme-aware length guard. Stored values are never truncated; a write
/// that would exceed the limit is rejected instead.
void _checkLength(String value, int maxLength, String field) {
  if (!isWithinLength(value, maxLength)) {
    throw ArgumentError('$field cannot be longer than $maxLength characters');
  }
}

/// Swaps [note] into [notes] at its indexed position, or appends it.
void _putNote(List<Note> notes, Map<String, int> index, Note note) {
  final at = index[note.id];
  if (at == null) {
    index[note.id] = notes.length;
    notes.add(note);
  } else {
    notes[at] = note;
  }
}

/// Points [index] at the current positions in [notes], in one pass.
void _reindexNotes(Map<String, int> index, List<Note> notes) {
  index.clear();
  for (var i = 0; i < notes.length; i++) {
    index[notes[i].id] = i;
  }
}

/// Rejects a write that would blank the note, overrun the title limit or
/// replace unreadable content.
String _validatedTitle(String title, NoteContent content, Note? existing) {
  final trimmed = title.trim();
  if (trimmed.isEmpty && !content.hasContent) {
    throw ArgumentError(
        'Note cannot be empty - title and content are both blank');
  }
  _checkLength(trimmed, AppConstants.maxTitleLength, 'Title');
  if (existing?.contentStatus == NoteContentStatus.unparseable) {
    throw StateError(
      'Cannot overwrite unparseable note content. Copy the raw data first.',
    );
  }
  return trimmed;
}

/// A tag stored before length limits existed stays editable; only a new or
/// changed tag is length-checked.
void _validateTags(List<String> tags, Note? existing) {
  for (final tag in tags) {
    final normalized = tag.trim();
    final alreadyStored = existing?.tags.any((t) => t.trim() == normalized);
    if (alreadyStored != true) {
      _checkLength(normalized, AppConstants.maxTagLength, 'Tag');
    }
  }
}

/// [note] with [source] renamed to [target], or null when it lacks [source].
/// Duplicates of the target are merged.
Note? _retag(Note note, String source, String target) {
  if (!note.tags.contains(source)) return null;
  final tags = <String>[];
  for (final tag in note.tags) {
    final next = tag == source ? target : tag;
    if (!tags.contains(next)) tags.add(next);
  }
  return note.copyWith(tags: tags, updatedAt: DateTime.now());
}

Note _withoutTag(Note note, String tag) => note.copyWith(
      tags: note.tags.where((t) => t != tag).toList(growable: false),
      updatedAt: DateTime.now(),
    );

/// [notes] with [updated] replacing the notes that share their id, keeping the
/// rest of the list in order.
List<Note> _withNotesReplaced(List<Note> notes, List<Note> updated) {
  final updatedIds = updated.map((note) => note.id).toSet();
  return [
    ...notes.where((note) => !updatedIds.contains(note.id)),
    ...updated,
  ];
}

Future<void> _saveIndexed(
  NotesMutations mutations,
  Note note,
  Note? previous,
) async {
  mutations._lastTagRename = null;
  if (note.archivedAt == null) {
    _putNote(mutations._notes, mutations._noteIndex, note);
  } else {
    mutations.archiveWrites.put(note);
  }
  if (previous != null) mutations._index(previous, delta: -1);
  mutations._index(note);
  // Anything still unreferenced after this save is an orphan.
  await mutations.imageStore.commitPending(mutations.referencedImages);
  mutations.onChanged?.call();
}
