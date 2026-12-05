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

  Note? _lastRemovedNote;
  Note? get lastRemovedNote => _lastRemovedNote;

  String _searchTerm = '';
  String get searchTerm => _searchTerm;
  String _lastSearchTerm = '';

  List<Folder> _folders = const [];
  List<Folder> get folders => _folders;

  String? _selectedFolderId;
  String? get selectedFolderId => _selectedFolderId;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    await _repo.init();
    _unfilteredNotes = await _repo.getAll();
    _folders = await _repo.getAllFolders();
    _updateView();
    _loading = false;
    notifyListeners();
  }

  void _updateView() {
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

  Future<void> addFolder(String name) async {
    final folder = Folder(
      id: _uuid.v4(),
      name: name.trim(),
      createdAt: DateTime.now(),
    );
    await _repo.upsertFolder(folder);
    _folders = [..._folders, folder];
    notifyListeners();
  }

  Future<void> renameFolder(String id, String newName) async {
    final folder = _folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return;
    final updated = folder.copyWith(name: newName.trim());
    await _repo.upsertFolder(updated);
    _folders = _folders.map((f) => f.id == id ? updated : f).toList();
    notifyListeners();
  }

  List<Note> _clearFolderFrom(List<Note> notes, String folderId, DateTime now) {
    return notes
        .map((n) => n.folderId == folderId
            ? n.copyWith(clearFolder: true, updatedAt: now)
            : n)
        .toList();
  }

  Future<void> deleteFolder(String id) async {
    final now = DateTime.now();
    final cleared = _clearFolderFrom(_unfilteredNotes, id, now);
    final batch = [
      for (var i = 0; i < cleared.length; i++)
        if (_unfilteredNotes[i].folderId == id) cleared[i],
    ];
    if (batch.isNotEmpty) await _repo.upsertAll(batch);
    await _repo.deleteFolder(id);
    _folders = _folders.where((f) => f.id != id).toList();
    if (_selectedFolderId == id) {
      _selectedFolderId = null;
    }
    _unfilteredNotes = cleared;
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
    _lastRemovedNote = null;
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
    _lastRemovedNote = null;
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
    _lastRemovedNote = note;
    _unfilteredNotes = _unfilteredNotes.where((n) => n.id != id).toList();
    _updateView();
    notifyListeners();
  }

  Future<void> undoRemove() async {
    final stashed = _lastRemovedNote;
    if (stashed == null) return;
    // The folder may have been deleted while the note sat in the undo slot.
    final note = stashed.folderId != null &&
            !_folders.any((f) => f.id == stashed.folderId)
        ? stashed.copyWith(clearFolder: true)
        : stashed;
    await _repo.upsert(note);
    _unfilteredNotes = [..._unfilteredNotes, note];
    if (identical(_lastRemovedNote, stashed)) {
      _lastRemovedNote = null;
    }
    _updateView();
    notifyListeners();
  }

  Note? find(String id) => _unfilteredNotes.firstWhereOrNull((n) => n.id == id);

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
