import 'package:collection/collection.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_query.dart';
import 'package:fox/services/settings_service.dart';

/// Where a search looks; browsing always follows the selected folder.
enum SearchScope {
  all,
  folder,
}

/// Owner of the note list's view preferences and of the selected folder and
/// tag, which the note and folder operations have to keep in step with.
///
/// Reads go straight to [SettingsService] with no second copy of a persisted
/// value. The controller notifies listeners; this owner does not.
class ViewPreferences {
  ViewPreferences(this._settings);

  final SettingsService _settings;

  /// The folder filter. Set it directly and persist with
  /// [persistFolderSelection].
  String? selectedFolderId;

  String? _selectedTag;

  /// The whole persisted [Settings] value, for callers that need a snapshot.
  Settings get settings => _settings.settings;

  bool get showTags => _settings.getShowTags();

  Future<void> setShowTags(bool value) => _settings.setShowTags(value);

  bool get showContent => _settings.getShowContent();

  Future<void> setShowContent(bool value) => _settings.setShowContent(value);

  bool get alternatingColors => _settings.getAlternatingColors();

  Future<void> setAlternatingColors(bool value) =>
      _settings.setAlternatingColors(value);

  bool get fabAnimation => _settings.getFabAnimation();

  Future<void> setFabAnimation(bool value) => _settings.setFabAnimation(value);

  Future<void> setListDensity(String value) =>
      _settings.save(_settings.settings.copyWith(density: value));

  Future<void> setHapticsEnabled(bool value) =>
      _settings.save(_settings.settings.copyWith(hapticsEnabled: value));

  Future<void> setIncludeArchived(bool value) => _settings.save(
        _settings.settings.copyWith(includeArchived: value),
      );

  /// Sort used when the selected folder has no override.
  SortBy get globalSort => _parseSort(_settings.getSortBy()) ?? SortBy.dateDesc;

  /// Sort for [folderId], falling back to [globalSort] when the folder has no
  /// override.
  SortBy sortFor(String? folderId) {
    if (folderId == null || folderId == AppConstants.unfiledFolderId) {
      return globalSort;
    }
    return _parseSort(_settings.getFolderSort(folderId)) ?? globalSort;
  }

  /// Persists the sort order. In a folder it writes that folder's override;
  /// with no folder filter it changes the global sort.
  Future<void> setSort(SortBy value, String? folderId) =>
      folderId != null && folderId != AppConstants.unfiledFolderId
          ? _settings.setFolderSort(folderId, value.name)
          : _settings.setSortBy(value.name);

  String? folderSort(String folderId) => _settings.getFolderSort(folderId);

  Future<void> setFolderSort(String folderId, String? sortBy) =>
      _settings.setFolderSort(folderId, sortBy);

  SearchScope get searchScope {
    final name = _settings.getSearchScope();
    return SearchScope.values.where((e) => e.name == name).firstOrNull ??
        SearchScope.all;
  }

  Future<void> setSearchScope(SearchScope scope) =>
      _settings.setSearchScope(scope.name);

  /// The folder filter as last written to settings, which a failed write
  /// leaves pointing at the old folder.
  String? get storedFolderSelection => _settings.getSelectedFolderId();

  Future<void> persistFolderSelection() =>
      _settings.setSelectedFolderId(selectedFolderId);

  /// Restores the persisted folder filter, clearing it when the folder is gone.
  Future<void> restoreFolderSelection(List<Folder> folders) async {
    final stored = _settings.getSelectedFolderId();
    if (stored == null) {
      selectedFolderId = null;
      return;
    }
    final valid = stored == AppConstants.unfiledFolderId ||
        folders.any((f) => f.id == stored);
    selectedFolderId = valid ? stored : null;
    if (!valid) {
      await _settings.setSelectedFolderId(null);
    }
  }

  String? get selectedTag => _selectedTag;

  /// Filters the list to [tag]. Not persisted; a stale tag is dropped when no
  /// note carries it any more.
  void selectTag(String? tag) =>
      _selectedTag = tag == null ? null : normalizeTag(tag);
}

SortBy? _parseSort(String? name) =>
    SortBy.values.where((e) => e.name == name).firstOrNull;
