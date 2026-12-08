import 'dart:async';

import 'package:characters/characters.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_content.dart';
import 'package:fox/models/search_filters.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/notes_query.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:uuid/uuid.dart';

export 'package:fox/services/notes_query.dart' show SortBy;

/// Where a search looks; browsing always follows the selected folder.
enum SearchScope {
  all,
  folder,
}

class NotesController extends ChangeNotifier {
  NotesController(
    this._repo, {
    SettingsService? settingsRepository,
    ImageStore? imageStore,
    NotesQuery? query,
  })  : _settingsRepository = settingsRepository ?? SettingsService(),
        imageStore = imageStore ?? ImageStore(),
        _query = query ?? const NotesQuery();
  final NoteAndFolderRepository _repo;

  final SettingsService _settingsRepository;

  /// Local image storage, shared with the editor so deletes can clean up files.
  final ImageStore imageStore;

  final NotesQuery _query;

  static const Uuid _uuid = Uuid();

  bool _loading = false;
  bool get loading => _loading;

  int _unreadableNotes = 0;

  /// Sort for the current folder filter.
  SortBy get sortBy => sortByFor(_selectedFolderId);

  /// Sort used when the selected folder has no override.
  SortBy get globalSortBy =>
      _parseSort(_settingsRepository.getSortBy()) ?? SortBy.dateDesc;

  /// Sort for [folderId], falling back to the global sort when the folder has
  /// no override.
  SortBy sortByFor(String? folderId) {
    if (folderId == null || folderId == AppConstants.unfiledFolderId) {
      return globalSortBy;
    }
    return _parseSort(_settingsRepository.getFolderSort(folderId)) ??
        globalSortBy;
  }

  static SortBy? _parseSort(String? name) =>
      SortBy.values.where((e) => e.name == name).firstOrNull;

  /// Notes and folders skipped because Hive could not decode them.
  int get unreadableNotes => _unreadableNotes;

  bool get showTags => _settingsRepository.getShowTags();

  bool get showContent => _settingsRepository.getShowContent();

  bool get alternatingColors => _settingsRepository.getAlternatingColors();

  bool get fabAnimation => _settingsRepository.getFabAnimation();

  /// The whole persisted [Settings] value, for callers that need a snapshot.
  Settings get settings => _settingsRepository.settings;

  List<Note> _unfilteredNotes = const [];
  List<Note> _visibleNotes = const [];
  List<Note> get notes => _visibleNotes;

  /// Notes in the trash, newest deletion first.
  List<Note> _trashedNotes = const [];
  List<Note> get trash => _trashedNotes;

  static int _deletionOrder(Note note) =>
      note.deletedAt?.millisecondsSinceEpoch ?? 0;

  bool get hasNotes => _unfilteredNotes.isNotEmpty;

  /// How many deletes can be undone in one session.
  static const int undoLimit = 10;

  final List<String> _undoStack = <String>[];

  bool get canUndo => _undoStack.isNotEmpty;

  Note? get lastRemovedNote =>
      _undoStack.isEmpty ? null : _findAny(_undoStack.last);

  List<Note> get allNotes => List.unmodifiable(_unfilteredNotes);

  /// Notes whose stored content cannot be parsed and must not be overwritten.
  List<Note> get brokenNotes => _unfilteredNotes
      .where((note) => note.contentStatus == NoteContentStatus.unparseable)
      .toList();

  /// Live (or undoable) reference count per attachment path, kept incrementally.
  final Map<String, int> _imageRefCounts = {};

  Set<String> get _referencedImages => _imageRefCounts.keys.toSet();

  void _indexNote(Note note, {int delta = 1}) {
    for (final path in note.embeddedImagePaths) {
      final next = (_imageRefCounts[path] ?? 0) + delta;
      if (next <= 0) {
        _imageRefCounts.remove(path);
      } else {
        _imageRefCounts[path] = next;
      }
    }
  }

  String _searchTerm = '';
  String get searchTerm => _searchTerm;
  String _lastSearchTerm = '';

  List<Folder> _folders = const [];
  List<Folder> get folders => _folders;

  /// Top-level folders, in creation order.
  List<Folder> get rootFolders =>
      _folders.where((f) => f.parentId == null).toList();

  /// Children of [parentId], in creation order.
  List<Folder> childFolders(String parentId) =>
      _folders.where((f) => f.parentId == parentId).toList();

  /// Folder name with its parent as a breadcrumb, e.g. "Work / Recipes".
  String folderPath(String id) {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return '';
    final parent = folder.parentId == null
        ? null
        : _folders.firstWhereOrNull((f) => f.id == folder.parentId);
    return parent == null ? folder.name : '${parent.name} / ${folder.name}';
  }

  String? _selectedFolderId;
  String? get selectedFolderId => _selectedFolderId;

  /// Read from settings so there is no second copy to load at startup.
  SearchScope get searchScope {
    final name = _settingsRepository.getSearchScope();
    return SearchScope.values.where((e) => e.name == name).firstOrNull ??
        SearchScope.all;
  }

  SearchFilters _filters = const SearchFilters();
  SearchFilters get filters => _filters;

  String? _selectedTag;
  String? get selectedTag => _selectedTag;

  _TagRename? _lastTagRename;

  /// Every tag in use, mapped to the number of notes carrying it. Ordered by
  /// note count (descending) and then alphabetically, so the chip row and the
  /// tag manager stay stable between rebuilds.
  Map<String, int> get tagCounts {
    final counts = <String, int>{};
    for (final note in _unfilteredNotes) {
      for (final tag in note.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return {for (final entry in entries) entry.key: entry.value};
  }

  List<String> get allTags => tagCounts.keys.toList(growable: false);

  /// Tag completions for [query]. Returns nothing until at least two
  /// characters have been typed, and skips tags already in [exclude].
  List<String> suggestTags(String query, {List<String> exclude = const []}) {
    final needle = query.trim().toLowerCase();
    if (needle.length < 2) return const [];
    return allTags
        .where((tag) => tag.startsWith(needle) && !exclude.contains(tag))
        .take(5)
        .toList(growable: false);
  }

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    await _repo.init();
    final all = [...await _repo.getAll()];
    await _purgeExpired(all);
    _unfilteredNotes = all.where((n) => n.deletedAt == null).toList();
    _trashedNotes = all.where((n) => n.deletedAt != null).toList()
      ..sort((a, b) => _deletionOrder(b).compareTo(_deletionOrder(a)));
    _folders = await _repo.getAllFolders();
    _unreadableNotes = _repo.unreadableRecords;
    _imageRefCounts.clear();
    // Trashed notes still own their images until the trash is purged.
    _unfilteredNotes.forEach(_indexNote);
    _trashedNotes.forEach(_indexNote);
    // A corrupt or skipped record reports no images, so a sweep would delete.
    final hasUnparseable = [..._unfilteredNotes, ..._trashedNotes].any(
      (note) => note.contentStatus == NoteContentStatus.unparseable,
    );
    if (!hasUnparseable && _unreadableNotes == 0) {
      await imageStore.sweep(_referencedImages);
    }
    await _restoreFolderFilter();
    _updateView();
    _loading = false;
    notifyListeners();
  }

  /// Permanently removes trashed notes older than [Note.trashRetention].
  Future<void> _purgeExpired(List<Note> notes) async {
    final cutoff = DateTime.now().subtract(Note.trashRetention);
    final expired =
        notes.where((n) => n.deletedAt?.isBefore(cutoff) ?? false).toList();
    for (final note in expired) {
      await _repo.delete(note.id);
    }
    notes.removeWhere((n) => expired.any((e) => e.id == n.id));
  }

  Future<void> _restoreFolderFilter() async {
    final stored = _settingsRepository.getSelectedFolderId();
    if (stored == null) {
      _selectedFolderId = null;
      return;
    }
    final valid = stored == AppConstants.unfiledFolderId ||
        _folders.any((f) => f.id == stored);
    _selectedFolderId = valid ? stored : null;
    if (!valid) {
      await _settingsRepository.setSelectedFolderId(null);
    }
  }

  void _updateView() {
    // A selected tag that no longer exists would hide every note with no way
    // back, so drop the filter once its tag disappears.
    final tag = _selectedTag;
    if (tag != null && !tagCounts.containsKey(tag)) _selectedTag = null;
    final scopeToFolder =
        _searchTerm.isEmpty || searchScope == SearchScope.folder;
    final candidates = _filters.isActive
        ? _unfilteredNotes.where(_matchesFilters).toList(growable: false)
        : _unfilteredNotes;
    _visibleNotes = _query.apply(
      candidates,
      folderId: scopeToFolder ? _selectedFolderId : null,
      tag: _selectedTag,
      searchTerm: _searchTerm,
      sortBy: sortBy,
    );
  }

  void setSearchTerm(String term) {
    _searchTerm = term;
    if (term == _lastSearchTerm) return;
    _lastSearchTerm = term;
    _updateView();
    notifyListeners();
  }

  /// Persists the sort order. In a folder it writes that folder's override;
  /// with no folder filter it changes the global sort. The view updates with
  /// the pending value first, so a caller that does not await still sees the
  /// new order; a failed write rolls the view back and rethrows so the caller
  /// can surface it.
  Future<void> setSortBy(SortBy value) async {
    final folderId = _selectedFolderId;
    final write = folderId != null && folderId != AppConstants.unfiledFolderId
        ? _settingsRepository.setFolderSort(folderId, value.name)
        : _settingsRepository.setSortBy(value.name);
    _updateView();
    notifyListeners();
    try {
      await write;
    } catch (e) {
      _updateView();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setShowTags(bool value) =>
      _persistPreference(_settingsRepository.setShowTags(value));

  Future<void> setShowContent(bool value) =>
      _persistPreference(_settingsRepository.setShowContent(value));

  Future<void> setAlternatingColors(bool value) =>
      _persistPreference(_settingsRepository.setAlternatingColors(value));

  Future<void> setFabAnimation(bool value) =>
      _persistPreference(_settingsRepository.setFabAnimation(value));

  /// Notifies with the pending value, then rolls back and rethrows when the
  /// write fails so the UI never keeps a preference that was not saved.
  Future<void> _persistPreference(Future<void> write) async {
    notifyListeners();
    try {
      await write;
    } catch (e) {
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setSelectedFolder(String? folderId) async {
    final previous = _selectedFolderId;
    _selectedFolderId = folderId;
    _updateView();
    notifyListeners();
    try {
      await _settingsRepository.setSelectedFolderId(folderId);
    } catch (e) {
      _selectedFolderId = previous;
      _updateView();
      notifyListeners();
      rethrow;
    }
  }

  void setSelectedTag(String? tag) {
    _selectedTag = tag?.trim().toLowerCase();
    _updateView();
    notifyListeners();
  }

  void setSearchScope(SearchScope scope) {
    if (searchScope == scope) return;
    final write = _settingsRepository.setSearchScope(scope.name);
    _updateView();
    notifyListeners();
    unawaited(write);
  }

  void setFilters(SearchFilters filters) {
    if (_filters == filters) return;
    _filters = filters;
    _updateView();
    notifyListeners();
  }

  void clearFilters() => setFilters(const SearchFilters());

  /// Renames [from] to [to] across every note that carries it. Notes that
  /// already have [to] are merged rather than duplicated. Returns whether any
  /// note actually changed, so callers only offer undo after a real rename.
  Future<bool> renameTag(String from, String to) async {
    final source = from.trim().toLowerCase();
    final target = to.trim().toLowerCase();
    if (source.isEmpty || target.isEmpty || source == target) return false;
    _checkLength(target, AppConstants.maxTagLength, 'Tag');

    final previous = <Note>[];
    final updated = <Note>[];
    for (final note in _unfilteredNotes) {
      if (!note.tags.contains(source)) continue;
      final tags = <String>[];
      for (final tag in note.tags) {
        final next = tag == source ? target : tag;
        if (!tags.contains(next)) tags.add(next);
      }
      previous.add(note);
      updated.add(note.copyWith(tags: tags, updatedAt: DateTime.now()));
    }
    if (updated.isEmpty) return false;

    await _repo.upsertAll(updated);
    _lastTagRename = _TagRename(
      previous: previous,
      previousSelectedTag: _selectedTag,
    );
    final updatedIds = updated.map((note) => note.id).toSet();
    _unfilteredNotes = [
      ..._unfilteredNotes.where((note) => !updatedIds.contains(note.id)),
      ...updated,
    ];
    if (_selectedTag == source) _selectedTag = target;
    _updateView();
    notifyListeners();
    return true;
  }

  /// Reverses the last [renameTag], putting every affected note back.
  Future<void> undoRenameTag() async {
    final rename = _lastTagRename;
    if (rename == null) return;
    await _repo.upsertAll(rename.previous);
    final restoredIds = rename.previous.map((note) => note.id).toSet();
    _unfilteredNotes = [
      ..._unfilteredNotes.where((note) => !restoredIds.contains(note.id)),
      ...rename.previous,
    ];
    _selectedTag = rename.previousSelectedTag;
    if (identical(_lastTagRename, rename)) _lastTagRename = null;
    _updateView();
    notifyListeners();
  }

  NoteMove? _lastMove;

  bool get canUndoMove => _lastMove != null;

  /// Files a note into [folderId], or unfiles it when [folderId] is null.
  ///
  /// Returns the move so the caller can undo this exact move later; a stale
  /// snackbar must not revert whatever happened most recently.
  Future<NoteMove?> moveToFolder(String noteId, String? folderId) async {
    final note = _unfilteredNotes.firstWhereOrNull((n) => n.id == noteId);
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
    _unfilteredNotes =
        _unfilteredNotes.map((n) => n.id == noteId ? updated : n).toList();
    _updateView();
    notifyListeners();
    return move;
  }

  /// Puts [move] back in its previous folder and position. When no move is
  /// given, undoes the most recent one.
  Future<void> undoMove([NoteMove? move]) async {
    final target = move ?? _lastMove;
    if (target == null) return;
    final note =
        _unfilteredNotes.firstWhereOrNull((n) => n.id == target.noteId);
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
      _unfilteredNotes = _unfilteredNotes
          .map((n) => n.id == target.noteId ? restored : n)
          .toList();
      _updateView();
    }
    if (identical(_lastMove, target)) _lastMove = null;
    notifyListeners();
  }

  /// Removes [tag] from every note. The notes themselves are kept.
  Future<void> deleteTag(String tag) async {
    final target = tag.trim().toLowerCase();
    if (target.isEmpty) return;

    final updated = <Note>[];
    for (final note in _unfilteredNotes) {
      if (!note.tags.contains(target)) continue;
      updated.add(
        note.copyWith(
          tags: note.tags.where((t) => t != target).toList(growable: false),
          updatedAt: DateTime.now(),
        ),
      );
    }
    if (updated.isEmpty) return;

    await _repo.upsertAll(updated);
    _lastTagRename = null;
    final updatedIds = updated.map((note) => note.id).toSet();
    _unfilteredNotes = [
      ..._unfilteredNotes.where((note) => !updatedIds.contains(note.id)),
      ...updated,
    ];
    if (_selectedTag == target) _selectedTag = null;
    _updateView();
    notifyListeners();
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
    notifyListeners();
  }

  Future<void> renameFolder(String id, String newName) async {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return;
    _checkLength(
        newName.trim(), AppConstants.maxFolderNameLength, 'Folder name');
    final updated = folder.copyWith(name: newName.trim());
    await _repo.upsertFolder(updated);
    _folders = _folders.map((f) => f.id == id ? updated : f).toList();
    notifyListeners();
  }

  Folder? _lastDeletedFolder;
  Folder? get lastDeletedFolder => _lastDeletedFolder;
  int _lastDeletedFolderIndex = 0;
  List<String> _lastDeletedFolderNoteIds = const [];
  List<String> _lastDeletedFolderChildIds = const [];
  String? _lastDeletedFolderFilter;
  String? _lastDeletedFolderSort;

  /// Deletes [id], moves its child folders up to its parent, and unfiles the
  /// notes in the folder and its children, without touching their timestamps.
  /// The folder, its memberships and its children stay in memory so
  /// [undoDeleteFolder] can put them back while the snackbar is visible.
  Future<void> deleteFolder(String id) async {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return;

    // Children move up to the deleted folder's parent, never to a ghost id.
    final children = _folders.where((f) => f.parentId == id).toList();
    final reparented = [
      for (final child in children)
        child.copyWith(
            parentId: folder.parentId, clearParent: folder.parentId == null),
    ];

    // Notes in the folder and in its children become unfiled.
    final affectedIds = {id, ...children.map((c) => c.id)};
    final members = _unfilteredNotes
        .where((n) => n.folderId != null && affectedIds.contains(n.folderId))
        .toList(growable: false);
    final unfiled = [for (final note in members) note.copyWith(folderId: null)];

    // Write the notes first: a failure here leaves the folders untouched, and
    // the catch block only has to roll back what was actually written.
    try {
      if (unfiled.isNotEmpty) await _repo.upsertAll(unfiled);
      for (final child in reparented) {
        await _repo.upsertFolder(child);
      }
      await _repo.deleteFolder(id);
    } catch (e) {
      try {
        if (unfiled.isNotEmpty) await _repo.upsertAll(members);
      } catch (_) {
        // Nothing more we can do; the caller reports the original error.
      }
      for (final child in children) {
        try {
          await _repo.upsertFolder(child);
        } catch (_) {
          // Same: best effort rollback.
        }
      }
      rethrow;
    }

    final index = _folders.indexWhere((f) => f.id == id);
    final unfiledById = {for (final n in unfiled) n.id: n};
    _unfilteredNotes = [
      for (final note in _unfilteredNotes) unfiledById[note.id] ?? note,
    ];
    final reparentedById = {for (final f in reparented) f.id: f};
    _folders = [
      for (final f in _folders)
        if (f.id != id) reparentedById[f.id] ?? f,
    ];
    _lastDeletedFolder = folder;
    _lastDeletedFolderIndex = index;
    _lastDeletedFolderNoteIds = [for (final n in members) n.id];
    _lastDeletedFolderChildIds = [for (final c in children) c.id];
    _lastDeletedFolderFilter = _selectedFolderId;
    _lastDeletedFolderSort = _settingsRepository.getFolderSort(id);
    // The stored filter and this folder's sort override both point at a folder
    // that no longer exists, so reset them. A stored selection is cleared even
    // when the in-memory filter points elsewhere.
    final storedSelection = _settingsRepository.getSelectedFolderId();
    final filterTouched =
        _selectedFolderId != null && affectedIds.contains(_selectedFolderId);
    if (filterTouched) {
      // Land on the notes that just moved out of the folder.
      _selectedFolderId = AppConstants.unfiledFolderId;
    }
    try {
      await _settingsRepository.setFolderSort(id, null);
      if (filterTouched ||
          (storedSelection != null && affectedIds.contains(storedSelection))) {
        await _settingsRepository.setSelectedFolderId(_selectedFolderId);
      }
    } catch (_) {
      // The filter is a convenience; a failed settings write must not leave
      // the in-memory view stale.
    }
    _updateView();
    notifyListeners();
  }

  /// Restores the folder deleted last, together with its memberships.
  Future<void> undoDeleteFolder() async {
    final folder = _lastDeletedFolder;
    if (folder == null) return;
    final ids = _lastDeletedFolderNoteIds.toSet();
    final restored = [
      for (final note in _unfilteredNotes)
        if (ids.contains(note.id)) note.copyWith(folderId: folder.id),
    ];

    final childIds = _lastDeletedFolderChildIds.toSet();
    final restoredChildren = [
      for (final child in _folders)
        if (childIds.contains(child.id)) child.copyWith(parentId: folder.id),
    ];

    await _repo.upsertFolder(folder);
    if (restored.isNotEmpty) await _repo.upsertAll(restored);
    for (final child in restoredChildren) {
      await _repo.upsertFolder(child);
    }

    final restoredById = {for (final n in restored) n.id: n};
    _unfilteredNotes = [
      for (final note in _unfilteredNotes) restoredById[note.id] ?? note,
    ];
    final restoredChildrenById = {for (final f in restoredChildren) f.id: f};
    _folders = [
      for (final f in _folders) restoredChildrenById[f.id] ?? f,
    ]..insert(_lastDeletedFolderIndex.clamp(0, _folders.length), folder);
    final filter = _lastDeletedFolderFilter;
    final sort = _lastDeletedFolderSort;
    if (filter != null) {
      _selectedFolderId = filter;
      try {
        await _settingsRepository.setSelectedFolderId(filter);
      } catch (_) {
        // Best effort, matching the delete path.
      }
    }
    if (sort != null) {
      try {
        await _settingsRepository.setFolderSort(folder.id, sort);
      } catch (_) {
        // Best effort, matching the delete path.
      }
    }
    _lastDeletedFolder = null;
    _lastDeletedFolderNoteIds = const [];
    _lastDeletedFolderChildIds = const [];
    _lastDeletedFolderFilter = null;
    _lastDeletedFolderSort = null;
    _updateView();
    notifyListeners();
  }

  String? getFolderName(String? folderId) {
    if (folderId == null) return null;
    return _folders.firstWhereOrNull((f) => f.id == folderId)?.name;
  }

  /// True when a folder other than [exceptId] already uses [name], compared
  /// trimmed and case-insensitively.
  bool folderNameExists(String name, {String? exceptId}) {
    final normalized = name.trim().toLowerCase();
    return _folders.any(
      (f) => f.id != exceptId && f.name.trim().toLowerCase() == normalized,
    );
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
    final trimmedTitle = title.trim();

    if (trimmedTitle.isEmpty && !content.hasContent) {
      throw ArgumentError(
          'Note cannot be empty - title and content are both blank');
    }
    _checkLength(trimmedTitle, AppConstants.maxTitleLength, 'Title');

    final existing = id == null
        ? null
        : _unfilteredNotes.firstWhereOrNull((n) => n.id == id);
    for (final tag in tags) {
      final normalized = tag.trim();
      // A tag stored before length limits existed stays editable; only a new
      // or changed tag is length-checked.
      final alreadyStored = existing?.tags.any((t) => t.trim() == normalized);
      if (alreadyStored != true) {
        _checkLength(normalized, AppConstants.maxTagLength, 'Tag');
      }
    }
    if (existing?.contentStatus == NoteContentStatus.unparseable) {
      throw StateError(
        'Cannot overwrite unparseable note content. Copy the raw data first.',
      );
    }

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
    _trashedNotes = _trashedNotes.where((n) => n.id != note.id).toList();
    _undoStack.remove(note.id);
    _lastTagRename = null;
    _unfilteredNotes = [
      ...(_unfilteredNotes.where((n) => n.id != note.id)),
      note,
    ];
    if (previous != null) _indexNote(previous, delta: -1);
    _indexNote(note);
    // Anything still unreferenced after this save is an orphan.
    await imageStore.commitPending(_referencedImages);
    _updateView();
    notifyListeners();
  }

  Future<void> setPinned(String id, bool pinned) async {
    final note = _unfilteredNotes.firstWhereOrNull((n) => n.id == id);
    if (note == null) return;
    final updated = note.copyWith(pinned: pinned, updatedAt: DateTime.now());
    await _repo.upsert(updated);
    _unfilteredNotes = [
      ...(_unfilteredNotes.where((n) => n.id != id)),
      updated,
    ];
    _updateView();
    notifyListeners();
  }

  /// Moves a note to the trash. The note keeps its folder and timestamp so a
  /// restore puts it back where it was.
  Future<void> remove(String id) async {
    final note = _unfilteredNotes.firstWhereOrNull((n) => n.id == id);
    if (note == null) return;
    final trashed = note.copyWith(deletedAt: DateTime.now());
    await _repo.upsert(trashed);
    _lastTagRename = null;
    _unfilteredNotes = _unfilteredNotes.where((n) => n.id != id).toList();
    _trashedNotes = [trashed, ..._trashedNotes];
    _pushUndo(id);
    _updateView();
    notifyListeners();
  }

  void _pushUndo(String id) {
    _undoStack.add(id);
    if (_undoStack.length > undoLimit) {
      _undoStack.removeRange(0, _undoStack.length - undoLimit);
    }
  }

  /// Restores the most recently trashed note that still exists.
  Future<void> undoRemove() async {
    while (_undoStack.isNotEmpty) {
      final id = _undoStack.removeLast();
      final note = _trashedNotes.firstWhereOrNull((n) => n.id == id);
      if (note == null) continue;
      await restore(id);
      return;
    }
  }

  /// Restores one note from the trash.
  Future<void> restore(String id) async {
    final note = _trashedNotes.firstWhereOrNull((n) => n.id == id);
    if (note == null) return;
    // The folder may have been deleted while the note sat in the trash.
    final folder = note.folderId;
    final folderGone = folder != null && !_folders.any((f) => f.id == folder);
    final restored = note.copyWith(
      deletedAt: null,
      folderId: folderGone ? null : folder,
    );
    await _repo.upsert(restored);
    _undoStack.remove(id);
    _trashedNotes = _trashedNotes.where((n) => n.id != id).toList();
    _unfilteredNotes = [..._unfilteredNotes, restored];
    _updateView();
    notifyListeners();
  }

  /// Deletes one trashed note for good.
  Future<void> deletePermanently(String id) async {
    final note = _trashedNotes.firstWhereOrNull((n) => n.id == id);
    if (note == null) return;
    await _repo.delete(id);
    _undoStack.remove(id);
    _trashedNotes = _trashedNotes.where((n) => n.id != id).toList();
    _indexNote(note, delta: -1);
    await imageStore.deleteUnreferenced(
      note.embeddedImagePaths,
      stillReferenced: _referencedImages,
    );
    notifyListeners();
  }

  /// Deletes every trashed note for good.
  Future<void> emptyTrash() async {
    for (final note in [..._trashedNotes]) {
      await _repo.delete(note.id);
      _indexNote(note, delta: -1);
      await imageStore.deleteUnreferenced(
        note.embeddedImagePaths,
        stillReferenced: _referencedImages,
      );
    }
    _undoStack.clear();
    _trashedNotes = const [];
    notifyListeners();
  }

  Note? _findAny(String id) {
    return _unfilteredNotes.firstWhereOrNull((n) => n.id == id) ??
        _trashedNotes.firstWhereOrNull((n) => n.id == id);
  }

  Note? find(String id) => _findAny(id);

  /// Grapheme-aware length guard. Stored values are never truncated; a write
  /// that would exceed the limit is rejected instead.
  static void _checkLength(String value, int maxLength, String field) {
    if (value.characters.length > maxLength) {
      throw ArgumentError('$field cannot be longer than $maxLength characters');
    }
  }

  bool _matchesFilters(Note note) {
    final filters = _filters;
    if (filters.pinnedOnly && !note.pinned) return false;
    final tag = filters.tag;
    if (tag != null) {
      final wanted = tag.toLowerCase();
      if (!note.tags.any((t) => t.toLowerCase() == wanted)) return false;
    }
    final color = filters.color;
    if (color != null && (note.color ?? '') != color) return false;
    final from = filters.from;
    if (from != null && note.updatedAt.isBefore(from)) return false;
    final to = filters.to;
    if (to != null && note.updatedAt.isAfter(to)) return false;
    return true;
  }
}

/// Snapshot of the notes touched by the last tag rename, kept so the rename
/// can be undone from the snackbar.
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
