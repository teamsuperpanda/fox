import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/view_preferences.dart';
import 'package:uuid/uuid.dart';

/// Every write to the stored folders, kept out of the note writes so the two
/// halves stay separately readable.
///
/// Owns the live folder list and the snapshot an undo restores. Unfiling the
/// notes a deleted folder held goes through the replace callback, so the owner
/// keeps its note index and image reference counts in step.
class FolderMutations {
  FolderMutations({
    required NoteAndFolderRepository repository,
    required ViewPreferences preferences,
    required List<Note> Function() notes,
    required void Function(List<Note> notes) replaceNotes,
    required VoidCallback onChanged,
  })  : _repo = repository,
        _preferences = preferences,
        _notes = notes,
        _replaceNotes = replaceNotes,
        _onChanged = onChanged;

  final NoteAndFolderRepository _repo;
  final ViewPreferences _preferences;
  final List<Note> Function() _notes;
  final void Function(List<Note> notes) _replaceNotes;
  final VoidCallback _onChanged;

  static const Uuid _uuid = Uuid();

  /// The live folders. Treat as read-only.
  List<Folder> get folders => _folders;
  List<Folder> _folders = const [];

  Folder? get lastDeletedFolder => _lastDeletedFolder;
  Folder? _lastDeletedFolder;
  int _lastDeletedFolderIndex = 0;
  List<String> _lastDeletedFolderNoteIds = const [];
  List<String> _lastDeletedFolderChildIds = const [];
  String? _lastDeletedFolderFilter;
  String? _lastDeletedFolderSort;

  /// Loads the stored folders.
  Future<void> load() async {
    _folders = await _repo.getAllFolders();
  }

  Future<void> addFolder(String name, {String? parentId}) async {
    _checkFolderName(name);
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
    _onChanged();
  }

  Future<void> renameFolder(String id, String newName) async {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return;
    _checkFolderName(newName);
    await _replaceFolder(folder.copyWith(name: newName.trim()));
  }

  /// Sets or clears a folder's icon and colour. Omitted arguments keep the
  /// current value; pass [clearIcon] or [clearColor] to remove one.
  Future<void> setFolderAppearance(
    String id, {
    String? icon,
    String? color,
    bool clearIcon = false,
    bool clearColor = false,
  }) async {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return;
    await _replaceFolder(
      folder.copyWith(
        icon: icon,
        color: color,
        clearIcon: clearIcon,
        clearColor: clearColor,
      ),
    );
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
    final members = _notesIn(_notes(), affectedIds);
    final unfiled = _unfiledNotes(members);

    await _writeFolderDelete(
      _repo,
      id,
      children,
      reparented,
      members,
      unfiled,
    );

    _replaceNotes(_withNotesReplaced(_notes(), unfiled));
    _folders = _foldersWithout(_folders, id, reparented);
    _rememberDeletedFolder(index, folder, children, members);
    final saved =
        await _clearDeletedFolderSettings(_preferences, id, affectedIds);
    _lastDeletedFolderFilter = saved.filter;
    _lastDeletedFolderSort = saved.sort;
    _onChanged();
  }

  /// Restores the folder deleted last, together with its memberships.
  Future<void> undoDeleteFolder() async {
    final folder = _lastDeletedFolder;
    if (folder == null) return;
    final restored = _membersToRestore(
      _notes(),
      _lastDeletedFolderNoteIds.toSet(),
      folder.id,
    );
    final restoredChildren = _childrenToRestore(
      _folders,
      _lastDeletedFolderChildIds.toSet(),
      folder.id,
    );

    await _writeFolderRestore(_repo, folder, restored, restoredChildren);

    _replaceNotes(_withNotesReplaced(_notes(), restored));
    _folders = _foldersWithRestored(
      _folders,
      restoredChildren,
      folder,
      _lastDeletedFolderIndex,
    );
    await _restoreFolderSettings(
      _preferences,
      folder.id,
      _lastDeletedFolderFilter,
      _lastDeletedFolderSort,
    );
    _forgetDeletedFolder();
    _onChanged();
  }

  Future<void> _replaceFolder(Folder updated) async {
    await _repo.upsertFolder(updated);
    _folders = _folders.map((f) => f.id == updated.id ? updated : f).toList();
    _onChanged();
  }

  void _rememberDeletedFolder(
    int index,
    Folder folder,
    List<Folder> children,
    List<Note> members,
  ) {
    _lastDeletedFolder = folder;
    _lastDeletedFolderIndex = index;
    _lastDeletedFolderNoteIds = [for (final n in members) n.id];
    _lastDeletedFolderChildIds = [for (final c in children) c.id];
  }

  void _forgetDeletedFolder() {
    _lastDeletedFolder = null;
    _lastDeletedFolderNoteIds = const [];
    _lastDeletedFolderChildIds = const [];
    _lastDeletedFolderFilter = null;
    _lastDeletedFolderSort = null;
  }
}

/// Grapheme-aware length guard. Stored values are never truncated; a write
/// that would exceed the limit is rejected instead.
void _checkFolderName(String name) {
  if (!isWithinLength(name.trim(), AppConstants.maxFolderNameLength)) {
    throw ArgumentError(
      'Folder name cannot be longer than ${AppConstants.maxFolderNameLength} '
      'characters',
    );
  }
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

/// [notes] with [updated] replacing the notes that share their id, keeping the
/// rest of the list in order.
List<Note> _withNotesReplaced(List<Note> notes, List<Note> updated) {
  final updatedIds = updated.map((note) => note.id).toSet();
  return [
    ...notes.where((note) => !updatedIds.contains(note.id)),
    ...updated,
  ];
}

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
