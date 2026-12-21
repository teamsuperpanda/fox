import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/search_filters.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/notes_mutations.dart';
import 'package:fox/services/notes_query.dart';
import 'package:fox/services/reminder_scheduler.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/view_preferences.dart';

export 'package:fox/services/notes_mutations.dart' show NoteMove;
export 'package:fox/services/notes_query.dart' show SortBy;
export 'package:fox/services/view_preferences.dart' show SearchScope;

/// The note list's state: composes the pure query layer, the mutation layer
/// and the view preferences, and notifies listeners when any of them changes.
class NotesController extends ChangeNotifier {
  NotesController(
    this._repo, {
    SettingsService? settingsRepository,
    ImageStore? imageStore,
    NotesQuery? query,
    ReminderScheduler? reminders,
  })  : _settingsRepository = settingsRepository ?? SettingsService(),
        imageStore = imageStore ?? ImageStore(),
        _query = query ?? const NotesQuery(),
        reminders = reminders ?? const DisabledReminderScheduler();

  final NoteAndFolderRepository _repo;

  /// Local notification scheduler for reminders, injectable for tests.
  final ReminderScheduler reminders;

  /// The backing store, for flows that write directly (import).
  NoteAndFolderRepository get repository => _repo;

  final SettingsService _settingsRepository;

  /// Local image storage, shared with the editor so deletes can clean up files.
  final ImageStore imageStore;

  final NotesQuery _query;

  late final ViewPreferences _preferences =
      ViewPreferences(_settingsRepository);

  late final NotesMutations _mutations = NotesMutations(
    _repo,
    preferences: _preferences,
    settingsRepository: _settingsRepository,
    imageStore: imageStore,
    onChanged: () {
      _updateView();
      unawaited(_syncReminders());
      notifyListeners();
    },
  );

  /// Note and folder writes, with their undo stacks.
  NotesMutations get mutations => _mutations;

  /// View preferences and the selected folder and tag.
  ViewPreferences get preferences => _preferences;

  bool _loading = false;
  bool get loading => _loading;

  String? _reminderSignature;

  /// Notes and title/reminder pairs last armed; mutations only reschedule
  /// when one of those changes, while load/resume always re-arm.
  String _signatureOfReminders(Iterable<Note> notes) {
    final entries = <String>[];
    for (final note in notes) {
      final at = note.remindAt;
      if (at == null) continue;
      entries.add('${note.id}|${at.millisecondsSinceEpoch}|${note.title}');
    }
    entries.sort();
    return entries.join('\n');
  }

  Future<void> _syncReminders({bool force = false}) async {
    final signature = _signatureOfReminders(_mutations.notes);
    if (!force && signature == _reminderSignature) return;
    final previous = _reminderSignature;
    _reminderSignature = signature;
    try {
      await reminders.sync(_mutations.notes);
    } catch (e) {
      _reminderSignature = previous;
      debugPrint('NotesController: failed to sync reminders: $e');
    }
  }

  /// Re-arms every future reminder, e.g. after returning to the app or after a
  /// permission change in system settings.
  Future<void> resyncReminders() => _syncReminders(force: true);

  int _unreadableNotes = 0;

  /// Notes and folders skipped because Hive could not decode them.
  int get unreadableNotes => _unreadableNotes;

  /// Sort for the current folder filter.
  SortBy get sortBy => _preferences.sortFor(_preferences.selectedFolderId);

  /// Sort used when the selected folder has no override.
  SortBy get globalSortBy => _preferences.globalSort;

  /// Sort for [folderId], falling back to the global sort when the folder has
  /// no override.
  SortBy sortByFor(String? folderId) => _preferences.sortFor(folderId);

  bool get showTags => _preferences.showTags;

  bool get showTagFilter => _settingsRepository.settings.showTagFilter;

  bool get showContent => _preferences.showContent;

  bool get alternatingColors => _preferences.alternatingColors;

  bool get fabAnimation => _preferences.fabAnimation;

  /// Note list row density, [Settings.comfortable] by default.
  String get listDensity => _preferences.settings.density;

  /// Whether confirmed actions fire a light haptic tap.
  bool get hapticsEnabled => _preferences.settings.hapticsEnabled;

  bool get includeArchived => _preferences.settings.includeArchived;

  /// The whole persisted [Settings] value, for callers that need a snapshot.
  Settings get settings => _preferences.settings;

  List<Note> get _unfilteredNotes => _mutations.notes;

  /// Active notes, plus archived ones when the preference includes them.
  List<Note> get _sourceNotes => includeArchived
      ? [..._mutations.notes, ..._mutations.archived]
      : _mutations.notes;

  List<Note> _visibleNotes = const [];
  List<Note> get notes => _visibleNotes;

  /// Archived notes are live data even when the main list is empty, so the
  /// search and archive actions stay reachable.
  bool get hasNotes =>
      _unfilteredNotes.isNotEmpty || _mutations.archived.isNotEmpty;

  /// Archived notes, newest archive first, so the archive page does not
  /// reorder itself after a restart.
  List<Note> get archivedNotes {
    final notes = [..._mutations.archived];
    notes.sort((a, b) => (b.archivedAt?.millisecondsSinceEpoch ?? 0)
        .compareTo(a.archivedAt?.millisecondsSinceEpoch ?? 0));
    return notes;
  }

  /// Every live note, archived included, so an export and its counts do not
  /// silently drop the archive.
  List<Note> get allNotes =>
      List.unmodifiable([..._unfilteredNotes, ..._mutations.archived]);

  /// Notes whose stored content cannot be parsed and must not be overwritten.
  List<Note> get brokenNotes => allNotes
      .where((note) => note.contentStatus == NoteContentStatus.unparseable)
      .toList();

  Note? get lastRemovedNote => _mutations.lastRemovedNote;

  List<Note> get trash => _mutations.trash;

  /// Deletes each trashed note in turn, so a failure keeps the rest listed.
  Future<void> emptyTrash() async {
    for (final note in [...trash]) {
      await _mutations.deleteNow(note.id);
    }
  }

  bool get canUndoMove => _mutations.canUndoMove;

  Folder? get lastDeletedFolder => _mutations.folderWrites.lastDeletedFolder;

  String _searchTerm = '';
  String get searchTerm => _searchTerm;
  String _lastSearchTerm = '';

  List<Folder> get folders => _mutations.folders;

  /// Top-level folders, in creation order.
  List<Folder> get rootFolders =>
      _mutations.folders.where((f) => f.parentId == null).toList();

  /// Children of [parentId], in creation order.
  List<Folder> childFolders(String parentId) =>
      _mutations.folders.where((f) => f.parentId == parentId).toList();

  /// Folder name with its parent as a breadcrumb, e.g. "Work / Recipes".
  String folderPath(String id) {
    final folder = _mutations.folders.firstWhereOrNull((f) => f.id == id);
    if (folder == null) return '';
    final parent = folder.parentId == null
        ? null
        : _mutations.folders.firstWhereOrNull((f) => f.id == folder.parentId);
    return parent == null ? folder.name : '${parent.name} / ${folder.name}';
  }

  String? get selectedFolderId => _preferences.selectedFolderId;

  SearchScope get searchScope => _preferences.searchScope;

  SearchFilters _filters = const SearchFilters();
  SearchFilters get filters => _filters;

  String? get selectedTag => _preferences.selectedTag;

  /// Every tag in use on a live note, active or archived, mapped to the number
  /// of notes carrying it. Archived notes are included so the count and the
  /// rename and delete sweeps below agree on what they cover. Tags added
  /// directly in the tag manager but not yet used by a note are included with
  /// a count of zero. Ordered by note count (descending) and then
  /// alphabetically, so the chip row and the tag manager stay stable between
  /// rebuilds.
  Map<String, int> get tagCounts {
    final counts = <String, int>{};
    for (final note in [..._unfilteredNotes, ..._mutations.archived]) {
      for (final tag in note.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    for (final tag in _mutations.standaloneTags) {
      counts.putIfAbsent(tag, () => 0);
    }
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return {for (final entry in entries) entry.key: entry.value};
  }

  /// Tags to show in the home filter chip row: only tags carried by at least
  /// one note, so a standalone tag added in the manager never offers a filter
  /// that matches nothing.
  Map<String, int> get filterTagCounts =>
      Map<String, int>.of(tagCounts)..removeWhere((_, count) => count == 0);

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
    await _mutations.load();
    _unreadableNotes = _mutations.unreadableRecords;
    // A corrupt or skipped record reports no images, so a sweep would delete.
    // Trashed and archived notes are indexed too, so their content counts here.
    final hasUnparseable =
        [..._unfilteredNotes, ..._mutations.archived, ...trash].any(
      (note) => note.contentStatus == NoteContentStatus.unparseable,
    );
    if (!hasUnparseable && _unreadableNotes == 0) {
      await imageStore.sweep(_mutations.referencedImages);
    }
    await _preferences.restoreFolderSelection(_mutations.folders);
    _updateView();
    await _syncReminders(force: true);
    _loading = false;
    notifyListeners();
  }

  void _updateView() {
    // A selected tag that has no notes (or is hidden with the filter row)
    // would hide every note with no visible chip to clear, so drop the filter.
    final tag = _preferences.selectedTag;
    if (tag != null && (!showTagFilter || (tagCounts[tag] ?? 0) <= 0)) {
      _preferences.selectTag(null);
    }
    final scopeToFolder =
        _searchTerm.isEmpty || searchScope == SearchScope.folder;
    final source = _sourceNotes;
    final candidates = _filters.isActive
        ? source.where(_matchesFilters).toList(growable: false)
        : source;
    _visibleNotes = _query.apply(
      candidates,
      folderId: scopeToFolder ? _preferences.selectedFolderId : null,
      tag: _preferences.selectedTag,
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
    final write = _preferences.setSort(value, _preferences.selectedFolderId);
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
      _persistPreference(_preferences.setShowTags(value));

  Future<void> setShowTagFilter(bool value) async {
    final previousTag = selectedTag;
    final write = _settingsRepository.save(
      _settingsRepository.settings.copyWith(showTagFilter: value),
    );
    if (!value && previousTag != null) {
      _preferences.selectTag(null);
      _updateView();
    }
    notifyListeners();
    try {
      await write;
    } catch (e) {
      if (!value && previousTag != null) {
        _preferences.selectTag(previousTag);
        _updateView();
      }
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setShowContent(bool value) =>
      _persistPreference(_preferences.setShowContent(value));

  Future<void> setAlternatingColors(bool value) =>
      _persistPreference(_preferences.setAlternatingColors(value));

  Future<void> setFabAnimation(bool value) =>
      _persistPreference(_preferences.setFabAnimation(value));

  Future<void> setListDensity(String value) =>
      _persistPreference(_preferences.setListDensity(value));

  Future<void> setHapticsEnabled(bool value) =>
      _persistPreference(_preferences.setHapticsEnabled(value));

  Future<void> setIncludeArchived(bool value) async {
    final write = _preferences.setIncludeArchived(value);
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

  bool get onboardingComplete =>
      _settingsRepository.settings.onboardingComplete;

  Future<void> completeOnboarding() => _persistPreference(
        _settingsRepository.save(
          _settingsRepository.settings.copyWith(onboardingComplete: true),
        ),
      );

  bool get swipeHintShown => _settingsRepository.settings.swipeHintShown;

  Future<void> markSwipeHintShown() => _persistPreference(
        _settingsRepository.save(
          _settingsRepository.settings.copyWith(swipeHintShown: true),
        ),
      );

  Future<void> setSelectedFolder(String? folderId) async {
    final previous = _preferences.selectedFolderId;
    _preferences.selectedFolderId = folderId;
    _updateView();
    notifyListeners();
    try {
      await _preferences.persistFolderSelection();
    } catch (e) {
      _preferences.selectedFolderId = previous;
      _updateView();
      notifyListeners();
      rethrow;
    }
  }

  void setSelectedTag(String? tag) {
    _preferences.selectTag(tag);
    _updateView();
    notifyListeners();
  }

  void setSearchScope(SearchScope scope) {
    if (searchScope == scope) return;
    final write = _preferences.setSearchScope(scope);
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

  String? getFolderName(String? folderId) {
    if (folderId == null) return null;
    return _mutations.folders.firstWhereOrNull((f) => f.id == folderId)?.name;
  }

  Folder? findFolder(String? folderId) {
    if (folderId == null) return null;
    return _mutations.folders.firstWhereOrNull((f) => f.id == folderId);
  }

  /// The live note with [id], or null once it is deleted or in the trash.
  Note? findNote(String? id) {
    if (id == null) return null;
    return _mutations.find(id);
  }

  /// Sets or clears a folder's icon and colour. Omitted arguments keep the
  /// current value; pass [clearIcon] or [clearColor] to remove one.
  Future<void> setFolderAppearance(
    String id, {
    String? icon,
    String? color,
    bool clearIcon = false,
    bool clearColor = false,
  }) =>
      _mutations.folderWrites.setFolderAppearance(
        id,
        icon: icon,
        color: color,
        clearIcon: clearIcon,
        clearColor: clearColor,
      );

  /// True when a folder other than [exceptId] already uses [name], compared
  /// trimmed and case-insensitively.
  bool folderNameExists(String name, {String? exceptId}) {
    final normalized = name.trim().toLowerCase();
    return _mutations.folders.any(
      (f) => f.id != exceptId && f.name.trim().toLowerCase() == normalized,
    );
  }

  Note? find(String id) => _mutations.find(id);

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
