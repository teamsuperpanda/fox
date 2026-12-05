import 'package:characters/characters.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/note_search.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:uuid/uuid.dart';

enum SortBy {
  titleAsc,
  titleDesc,
  dateAsc,
  dateDesc,
}

class NotesController extends ChangeNotifier {
  NotesController(this._repo, {SettingsService? settingsRepository})
      : _settingsRepository = settingsRepository ?? SettingsService();
  final NoteAndFolderRepository _repo;

  final SettingsService _settingsRepository;

  static const Uuid _uuid = Uuid();

  bool _loading = false;
  bool get loading => _loading;

  int _unreadableNotes = 0;

  /// Notes and folders skipped because Hive could not decode them.
  int get unreadableNotes => _unreadableNotes;

  SortBy get sortBy {
    final name = _settingsRepository.getSortBy();
    return SortBy.values.where((e) => e.name == name).firstOrNull ??
        SortBy.dateDesc;
  }

  bool get showTags => _settingsRepository.getShowTags();

  bool get showContent => _settingsRepository.getShowContent();

  bool get alternatingColors => _settingsRepository.getAlternatingColors();

  bool get fabAnimation => _settingsRepository.getFabAnimation();

  List<Note> _unfilteredNotes = const [];
  List<Note> _visibleNotes = const [];
  List<Note> get notes => _visibleNotes;

  bool get hasNotes => _unfilteredNotes.isNotEmpty;

  List<Note> get allNotes => List.unmodifiable(_unfilteredNotes);

  /// Notes whose stored content cannot be parsed and must not be overwritten.
  List<Note> get brokenNotes => _unfilteredNotes
      .where((note) => note.contentStatus == NoteContentStatus.unparseable)
      .toList();

  static const int _maxUndoDepth = 20;
  final List<Note> _removedNotes = [];
  Note? get lastRemovedNote =>
      _removedNotes.isEmpty ? null : _removedNotes.last;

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
    _unfilteredNotes = await _repo.getAll();
    _folders = await _repo.getAllFolders();
    _unreadableNotes = _repo.unreadableRecords;
    _updateView();
    _loading = false;
    notifyListeners();
  }

  void _updateView() {
    // A selected tag that no longer exists would hide every note with no way
    // back, so drop the filter once its tag disappears.
    final tag = _selectedTag;
    if (tag != null && !tagCounts.containsKey(tag)) _selectedTag = null;
    _visibleNotes = _filterAndSort(_unfilteredNotes);
  }

  void setSearchTerm(String term) {
    _searchTerm = term;
    if (term == _lastSearchTerm) return;
    _lastSearchTerm = term;
    _updateView();
    notifyListeners();
  }

  /// Persists the sort order. The view updates with the pending value first,
  /// so a caller that does not await still sees the new order; a failed write
  /// rolls the view back and rethrows so the caller can surface it.
  Future<void> setSortBy(SortBy value) async {
    final write = _settingsRepository.setSortBy(value.name);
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

  void setSelectedFolder(String? folderId) {
    _selectedFolderId = folderId;
    _updateView();
    notifyListeners();
  }

  void setSelectedTag(String? tag) {
    _selectedTag = tag?.trim().toLowerCase();
    _updateView();
    notifyListeners();
  }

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
    if (_selectedFolderId != null && affectedIds.contains(_selectedFolderId)) {
      // Land on the notes that just moved out of the folder.
      _selectedFolderId = AppConstants.unfiledFolderId;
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
    _lastDeletedFolder = null;
    _lastDeletedFolderNoteIds = const [];
    _lastDeletedFolderChildIds = const [];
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
    required Document content,
    String? id,
    bool pinned = false,
    List<String> tags = const [],
    String? folderId,
    String? color,
  }) async {
    final trimmedTitle = title.trim();
    final plainText = content.toPlainText().trim();

    if (trimmedTitle.isEmpty && plainText.isEmpty) {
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
      content: Note.documentToContent(content),
      pinned: pinned,
      updatedAt: DateTime.now(),
      tags: tags,
      folderId: folderId,
      color: color,
    );
    await _repo.upsert(note);
    _lastTagRename = null;
    _unfilteredNotes = [
      ...(_unfilteredNotes.where((n) => n.id != note.id)),
      note,
    ];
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

  Future<void> remove(String id) async {
    final note = _unfilteredNotes.firstWhereOrNull((n) => n.id == id);
    if (note == null) return;
    await _repo.delete(id);
    _removedNotes.add(note);
    if (_removedNotes.length > _maxUndoDepth) _removedNotes.removeAt(0);
    _lastTagRename = null;
    _unfilteredNotes = _unfilteredNotes.where((n) => n.id != id).toList();
    _updateView();
    notifyListeners();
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
    _unfilteredNotes = [..._unfilteredNotes, note];
    _updateView();
    notifyListeners();
  }

  Note? find(String id) => _unfilteredNotes.firstWhereOrNull((n) => n.id == id);

  /// Grapheme-aware length guard. Stored values are never truncated; a write
  /// that would exceed the limit is rejected instead.
  static void _checkLength(String value, int maxLength, String field) {
    if (value.characters.length > maxLength) {
      throw ArgumentError('$field cannot be longer than $maxLength characters');
    }
  }

  List<Note> _filterAndSort(List<Note> list) {
    final copy = [...list];
    final sort = sortBy;

    if (_selectedFolderId != null) {
      if (_selectedFolderId == AppConstants.unfiledFolderId) {
        copy.retainWhere((note) => note.folderId == null);
      } else {
        copy.retainWhere((note) => note.folderId == _selectedFolderId);
      }
    }

    if (_selectedTag != null) {
      copy.retainWhere((note) => note.tags.contains(_selectedTag));
    }

    final query = SearchQuery(_searchTerm);
    Map<String, int>? relevance;
    if (!query.isEmpty) {
      relevance = <String, int>{};
      copy.retainWhere((note) {
        final score = scoreNote(note, query);
        if (score == null) return false;
        relevance![note.id] = score;
        return true;
      });
    }

    copy.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;

      if (relevance != null) {
        final byScore = relevance[b.id]!.compareTo(relevance[a.id]!);
        if (byScore != 0) return byScore;
      }

      switch (sort) {
        case SortBy.titleAsc:
          return _compareTitles(a, b);
        case SortBy.titleDesc:
          return _compareTitles(b, a);
        case SortBy.dateAsc:
          return a.updatedAt.compareTo(b.updatedAt);
        case SortBy.dateDesc:
          return b.updatedAt.compareTo(a.updatedAt);
      }
    });
    return copy;
  }

  /// Case-insensitive title ordering. Equal titles fall back to newest first,
  /// then to id, so the order is deterministic.
  static int _compareTitles(Note a, Note b) {
    final byTitle = _titleSortKey(a.title).compareTo(_titleSortKey(b.title));
    if (byTitle != 0) return byTitle;
    final byDate = b.updatedAt.compareTo(a.updatedAt);
    if (byDate != 0) return byDate;
    return a.id.compareTo(b.id);
  }
}

/// Latin letters whose diacritic variants fold onto the plain letter for
/// sorting, so "Éclair" sorts with "Eclair" instead of after "Zebra".
const Map<String, String> _diacriticGroups = {
  'a': 'áàâäãåāăą',
  'c': 'çćč',
  'd': 'ď',
  'e': 'éèêëēėęě',
  'g': 'ğ',
  'i': 'íìîïīį',
  'l': 'ł',
  'n': 'ñńň',
  'o': 'óòôöõōőø',
  'r': 'ř',
  's': 'śšş',
  't': 'ť',
  'u': 'úùûüūůű',
  'y': 'ýÿ',
  'z': 'źżž',
};

final Map<int, String> _diacriticFolds = {
  for (final group in _diacriticGroups.entries)
    for (final rune in group.value.runes) rune: group.key,
};

/// Lower-cases [title] and folds the diacritics above so titles compare
/// case-insensitively and accented letters sort with their base letter.
String _titleSortKey(String title) {
  final buffer = StringBuffer();
  for (final rune in title.toLowerCase().runes) {
    buffer.write(_diacriticFolds[rune] ?? String.fromCharCode(rune));
  }
  return buffer.toString();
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
