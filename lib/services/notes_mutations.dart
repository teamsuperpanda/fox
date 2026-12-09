import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_content.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/view_preferences.dart';
import 'package:uuid/uuid.dart';

/// Owner of every write to the stored notes and folders.
///
/// Keeps the live lists, the undo stacks and the attachment reference counts,
/// and calls [onChanged] once a change has landed in memory so the owner can
/// rebuild the visible list. It never notifies listeners itself.
class NotesMutations {
  NotesMutations(
    this._repo, {
    ViewPreferences? preferences,
    ImageStore? imageStore,
    this.onChanged,
  })  : preferences = preferences ?? ViewPreferences(SettingsService()),
        imageStore = imageStore ?? ImageStore();

  final NoteAndFolderRepository _repo;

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

  /// The live folders. Treat as read-only.
  List<Folder> get folders => _folders;
  List<Folder> _folders = const [];

  /// Notes and folders skipped because Hive could not decode them.
  int get unreadableRecords => _repo.unreadableRecords;

  /// Live (or undoable) reference count per attachment path, kept incrementally.
  final Map<String, int> _imageRefCounts = {};

  Set<String> get referencedImages => _imageRefCounts.keys.toSet();

  final List<Note> _removedNotes = [];

  Note? get lastRemovedNote =>
      _removedNotes.isEmpty ? null : _removedNotes.last;

  NoteMove? _lastMove;

  bool get canUndoMove => _lastMove != null;

  _TagRename? _lastTagRename;

  Folder? _lastDeletedFolder;
  Folder? get lastDeletedFolder => _lastDeletedFolder;
  int _lastDeletedFolderIndex = 0;
  List<String> _lastDeletedFolderNoteIds = const [];
  List<String> _lastDeletedFolderChildIds = const [];
  String? _lastDeletedFolderFilter;
  String? _lastDeletedFolderSort;

  /// Reloads every note and folder and rebuilds the attachment index.
  Future<void> load() async {
    await _repo.init();
    _replaceNotes(await _repo.getAll());
    _folders = await _repo.getAllFolders();
    _imageRefCounts.clear();
    _notes.forEach(_index);
  }

  Note? find(String id) {
    final index = _noteIndex[id];
    return index == null ? null : _notes[index];
  }

  /// Replaces the whole note list and rebuilds the id index once.
  void _replaceNotes(List<Note> notes) {
    _notes = List<Note>.of(notes);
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

  Future<void> addOrUpdate({
    required String title,
    required NoteContent content,
    String? id,
    bool pinned = false,
    List<String> tags = const [],
    String? folderId,
    String? color,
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
    );
    final previous = find(note.id);
    await _repo.upsert(note);
    _lastTagRename = null;
    _putNote(_notes, _noteIndex, note);
    if (previous != null) _index(previous, delta: -1);
    _index(note);
    // Anything still unreferenced after this save is an orphan.
    await imageStore.commitPending(referencedImages);
    onChanged?.call();
  }

  Future<void> setPinned(String id, bool pinned) async {
    final note = find(id);
    if (note == null) return;
    final updated = note.copyWith(pinned: pinned, updatedAt: DateTime.now());
    await _repo.upsert(updated);
    _putNote(_notes, _noteIndex, updated);
    onChanged?.call();
  }

  /// Archives a note so it leaves the main list but is not deleted.
  Future<void> archive(String id) async {
    final note = find(id);
    if (note == null || note.isArchived) return;
    final archived = note.copyWith(archivedAt: DateTime.now());
    await _repo.upsert(archived);
    _putNote(_notes, _noteIndex, archived);
    onChanged?.call();
  }

  /// Moves an archived note back to the main list.
  Future<void> unarchive(String id) async {
    final note = find(id);
    if (note == null || !note.isArchived) return;
    final restored = note.copyWith(archivedAt: null);
    await _repo.upsert(restored);
    _putNote(_notes, _noteIndex, restored);
    onChanged?.call();
  }

  Future<void> remove(String id) async {
    final note = find(id);
    if (note == null) return;
    await _repo.delete(id);
    _removedNotes.add(note);
    if (_removedNotes.length > _maxUndoDepth) {
      // The evicted note can no longer be undone, so only its images are
      // unreachable; the others keep theirs until their own slot drops off.
      final evicted = _removedNotes.removeAt(0);
      _index(evicted, delta: -1);
      await imageStore.deleteUnreferenced(
        evicted.embeddedImagePaths,
        stillReferenced: referencedImages,
      );
    }
    _lastTagRename = null;
    // Stored records without a unique id can share one, so drop every match
    // rather than leaving a duplicate behind in the index.
    _notes.removeWhere((n) => n.id == id);
    _reindexNotes(_noteIndex, _notes);
    onChanged?.call();
  }

  /// Restores the most recently deleted note. A newer delete that happens
  /// during the write stays on the stack and is restored next.
  Future<void> undoRemove() async {
    if (_removedNotes.isEmpty) return;
    final stashed = _removedNotes.last;
    // The folder may have been deleted while the note sat in the undo slot.
    final note = stashed.folderId != null &&
            !_folders.any((f) => f.id == stashed.folderId)
        ? stashed.copyWith(folderId: null)
        : stashed;
    await _repo.upsert(note);
    _removedNotes.remove(stashed);
    _putNote(_notes, _noteIndex, note);
    onChanged?.call();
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
    _putNote(_notes, _noteIndex, updated);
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
              !_folders.any((f) => f.id == target.fromFolderId)
          ? null
          : target.fromFolderId;
      final restored = note.copyWith(
        folderId: fromFolderId,
        updatedAt: target.fromUpdatedAt,
      );
      await _repo.upsert(restored);
      _putNote(_notes, _noteIndex, restored);
    }
    if (identical(_lastMove, target)) _lastMove = null;
    onChanged?.call();
  }

  /// Renames [from] to [to] across every note that carries it. Notes that
  /// already have [to] are merged rather than duplicated. Returns whether any
  /// note actually changed, so callers only offer undo after a real rename.
  Future<bool> renameTag(String from, String to) async {
    final source = normalizeTag(from);
    final target = normalizeTag(to);
    if (source.isEmpty || target.isEmpty || source == target) return false;
    _checkLength(target, AppConstants.maxTagLength, 'Tag');

    final previous = <Note>[];
    final updated = <Note>[];
    for (final note in _notes) {
      final retagged = _retag(note, source, target);
      if (retagged == null) continue;
      previous.add(note);
      updated.add(retagged);
    }
    if (updated.isEmpty) return false;

    await _repo.upsertAll(updated);
    _lastTagRename = _TagRename(
      previous: previous,
      previousSelectedTag: preferences.selectedTag,
    );
    _replaceNotes(_withNotesReplaced(_notes, updated));
    if (preferences.selectedTag == source) preferences.selectTag(target);
    onChanged?.call();
    return true;
  }

  /// Reverses the last [renameTag], putting every affected note back.
  Future<void> undoRenameTag() async {
    final rename = _lastTagRename;
    if (rename == null) return;
    await _repo.upsertAll(rename.previous);
    _replaceNotes(_withNotesReplaced(_notes, rename.previous));
    preferences.selectTag(rename.previousSelectedTag);
    if (identical(_lastTagRename, rename)) _lastTagRename = null;
    onChanged?.call();
  }

  /// Removes [tag] from every note. The notes themselves are kept.
  Future<void> deleteTag(String tag) async {
    final target = normalizeTag(tag);
    if (target.isEmpty) return;

    final updated = <Note>[];
    for (final note in _notes) {
      if (!note.tags.contains(target)) continue;
      updated.add(_withoutTag(note, target));
    }
    if (updated.isEmpty) return;

    await _repo.upsertAll(updated);
    _lastTagRename = null;
    _replaceNotes(_withNotesReplaced(_notes, updated));
    if (preferences.selectedTag == target) preferences.selectTag(null);
    onChanged?.call();
  }

  Future<void> addFolder(String name, {String? parentId}) async {
    _checkLength(name.trim(), AppConstants.maxFolderNameLength, 'Folder name');
    if (parentId != null) {
      final parent = _folders.firstWhereOrNull((f) => f.id == parentId);
      if (parent == null) {
        throw ArgumentError('Unknown parent folder: $parentId');
      }
      if (parent.parentId != null) {
        throw ArgumentError('Folders can only nest one level deep');
      }
    }
    final folder = Folder(
      id: _uuid.v4(),
      name: name.trim(),
      createdAt: DateTime.now(),
      parentId: parentId,
    );
    await _repo.upsertFolder(folder);
    _folders = [..._folders, folder];
    onChanged?.call();
  }

  Future<void> renameFolder(String id, String newName) async {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return;
    _checkLength(
        newName.trim(), AppConstants.maxFolderNameLength, 'Folder name');
    final updated = folder.copyWith(name: newName.trim());
    await _repo.upsertFolder(updated);
    _folders = _folders.map((f) => f.id == id ? updated : f).toList();
    onChanged?.call();
  }

  /// Deletes [id], moves its child folders up to its parent, and unfiles the
  /// notes in the folder and its children, without touching their timestamps.
  /// The folder, its memberships and its children stay in memory so
  /// [undoDeleteFolder] can put them back while the snackbar is visible.
  Future<void> deleteFolder(String id) async {
    final index = _indexOfFolder(_folders, id);
    if (index < 0) return;
    final folder = _folders[index];

    // Children move up to the deleted folder's parent, never to a ghost id.
    final children = _childFolders(_folders, id);
    final reparented = _reparentedChildren(children, folder);
    final affectedIds = _affectedFolderIds(id, children);
    final members = _notesIn(_notes, affectedIds);
    final unfiled = _unfiledNotes(members);

    await _writeFolderDelete(
      _repo,
      id,
      children,
      reparented,
      members,
      unfiled,
    );

    _replaceNotes(_withNotesReplaced(_notes, unfiled));
    _folders = _foldersWithout(_folders, id, reparented);
    _lastDeletedFolder = folder;
    _lastDeletedFolderIndex = index;
    _lastDeletedFolderNoteIds = [for (final n in members) n.id];
    _lastDeletedFolderChildIds = [for (final c in children) c.id];
    final saved =
        await _clearDeletedFolderSettings(preferences, id, affectedIds);
    _lastDeletedFolderFilter = saved.filter;
    _lastDeletedFolderSort = saved.sort;
    onChanged?.call();
  }

  /// Restores the folder deleted last, together with its memberships.
  Future<void> undoDeleteFolder() async {
    final folder = _lastDeletedFolder;
    if (folder == null) return;
    final restored = _membersToRestore(
      _notes,
      _lastDeletedFolderNoteIds.toSet(),
      folder.id,
    );
    final restoredChildren = _childrenToRestore(
      _folders,
      _lastDeletedFolderChildIds.toSet(),
      folder.id,
    );

    await _writeFolderRestore(_repo, folder, restored, restoredChildren);

    _replaceNotes(_withNotesReplaced(_notes, restored));
    _folders = _foldersWithRestored(
      _folders,
      restoredChildren,
      folder,
      _lastDeletedFolderIndex,
    );
    await _restoreFolderSettings(
      preferences,
      folder.id,
      _lastDeletedFolderFilter,
      _lastDeletedFolderSort,
    );
    _lastDeletedFolder = null;
    _lastDeletedFolderNoteIds = const [];
    _lastDeletedFolderChildIds = const [];
    _lastDeletedFolderFilter = null;
    _lastDeletedFolderSort = null;
    onChanged?.call();
  }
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
  });

  final List<Note> previous;
  final String? previousSelectedTag;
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

/// [folders] without [id], with [reparented] children replacing their old
/// entries.
List<Folder> _foldersWithout(
  List<Folder> folders,
  String id,
  List<Folder> reparented,
) {
  final byId = {for (final folder in reparented) folder.id: folder};
  return [
    for (final folder in folders)
      if (folder.id != id) byId[folder.id] ?? folder,
  ];
}

/// [folders] with [children] replaced and [restored] put back at [index].
List<Folder> _foldersWithRestored(
  List<Folder> folders,
  List<Folder> children,
  Folder restored,
  int index,
) {
  final byId = {for (final folder in children) folder.id: folder};
  return [
    for (final folder in folders) byId[folder.id] ?? folder,
  ]..insert(index.clamp(0, folders.length), restored);
}

List<Folder> _reparentedChildren(List<Folder> children, Folder parent) => [
      for (final child in children)
        child.copyWith(
            parentId: parent.parentId, clearParent: parent.parentId == null),
    ];

int _indexOfFolder(List<Folder> folders, String id) =>
    folders.indexWhere((folder) => folder.id == id);

List<Folder> _childFolders(List<Folder> folders, String id) =>
    folders.where((folder) => folder.parentId == id).toList();

Set<String> _affectedFolderIds(String id, List<Folder> children) => {
      id,
      ...children.map((child) => child.id),
    };

List<Note> _unfiledNotes(List<Note> members) => [
      for (final note in members) note.copyWith(folderId: null),
    ];

List<Note> _notesIn(List<Note> notes, Set<String> folderIds) => notes
    .where((n) => n.folderId != null && folderIds.contains(n.folderId))
    .toList(growable: false);

/// Writes the unfiled notes first, so a failure leaves the folders untouched,
/// then the reparented children, then the delete. A failure rolls back what
/// was already written and rethrows the original error.
Future<void> _writeFolderDelete(
  NoteAndFolderRepository repo,
  String id,
  List<Folder> children,
  List<Folder> reparented,
  List<Note> members,
  List<Note> unfiled,
) async {
  try {
    if (unfiled.isNotEmpty) await repo.upsertAll(unfiled);
    for (final child in reparented) {
      await repo.upsertFolder(child);
    }
    await repo.deleteFolder(id);
  } catch (e) {
    await _rollbackFolderDelete(repo, children, members, unfiled);
    rethrow;
  }
}

/// Best effort: the caller reports the original error.
Future<void> _rollbackFolderDelete(
  NoteAndFolderRepository repo,
  List<Folder> children,
  List<Note> members,
  List<Note> unfiled,
) async {
  try {
    if (unfiled.isNotEmpty) await repo.upsertAll(members);
  } catch (_) {
    // Nothing more we can do.
  }
  for (final child in children) {
    try {
      await repo.upsertFolder(child);
    } catch (_) {
      // Same: best effort rollback.
    }
  }
}

/// Resets the stored filter and this folder's sort override, which both point
/// at a folder that no longer exists. A stored selection is cleared even when
/// the in-memory filter points elsewhere. Returns the values an undo restores.
Future<({String? filter, String? sort})> _clearDeletedFolderSettings(
  ViewPreferences preferences,
  String id,
  Set<String> affectedIds,
) async {
  final filter = preferences.selectedFolderId;
  final sort = preferences.folderSort(id);
  final storedSelection = preferences.storedFolderSelection;
  final filterTouched = filter != null && affectedIds.contains(filter);
  if (filterTouched) {
    // Land on the notes that just moved out of the folder.
    preferences.selectedFolderId = AppConstants.unfiledFolderId;
  }
  try {
    await preferences.setFolderSort(id, null);
    if (filterTouched ||
        (storedSelection != null && affectedIds.contains(storedSelection))) {
      await preferences.persistFolderSelection();
    }
  } catch (_) {
    // The filter is a convenience; a failed settings write must not leave the
    // in-memory view stale.
  }
  return (filter: filter, sort: sort);
}

Future<void> _writeFolderRestore(
  NoteAndFolderRepository repo,
  Folder folder,
  List<Note> restored,
  List<Folder> restoredChildren,
) async {
  await repo.upsertFolder(folder);
  if (restored.isNotEmpty) await repo.upsertAll(restored);
  for (final child in restoredChildren) {
    await repo.upsertFolder(child);
  }
}

List<Note> _membersToRestore(
  List<Note> notes,
  Set<String> ids,
  String folderId,
) =>
    [
      for (final note in notes)
        if (ids.contains(note.id)) note.copyWith(folderId: folderId),
    ];

List<Folder> _childrenToRestore(
  List<Folder> folders,
  Set<String> ids,
  String folderId,
) =>
    [
      for (final child in folders)
        if (ids.contains(child.id)) child.copyWith(parentId: folderId),
    ];

/// Best effort, matching the delete path: a failed settings write must not stop
/// the folder and its notes from coming back.
Future<void> _restoreFolderSettings(
  ViewPreferences preferences,
  String folderId,
  String? filter,
  String? sort,
) async {
  if (filter != null) {
    preferences.selectedFolderId = filter;
    try {
      await preferences.persistFolderSelection();
    } catch (_) {
      // Best effort.
    }
  }
  if (sort != null) {
    try {
      await preferences.setFolderSort(folderId, sort);
    } catch (_) {
      // Best effort.
    }
  }
}
