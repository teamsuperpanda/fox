import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_query.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/view_preferences.dart';

Folder folder(String id, {String? parentId}) => Folder(
      id: id,
      name: id,
      createdAt: DateTime(2026),
      parentId: parentId,
    );

void main() {
  group('ViewPreferences', () {
    late SettingsService settings;
    late ViewPreferences preferences;

    setUp(() {
      settings = SettingsService();
      preferences = ViewPreferences(settings);
    });

    test('defaults to the in-memory settings when nothing is stored', () {
      expect(preferences.globalSort, SortBy.dateDesc);
      expect(preferences.showTags, isTrue);
      expect(preferences.showContent, isTrue);
      expect(preferences.alternatingColors, isFalse);
      expect(preferences.fabAnimation, isTrue);
      expect(preferences.settings.density, Settings.comfortable);
      expect(preferences.searchScope, SearchScope.all);
      expect(preferences.selectedFolderId, isNull);
      expect(preferences.selectedTag, isNull);
    });

    test('persists the list density and reads it back', () async {
      await preferences.setListDensity(Settings.compact);

      expect(preferences.settings.density, Settings.compact);
      expect(settings.settings.density, Settings.compact);
    });

    test('persists the global sort and reads it back', () async {
      await preferences.setSort(SortBy.titleAsc, null);
      expect(preferences.globalSort, SortBy.titleAsc);
      expect(settings.settings.sortBy, 'titleAsc');
    });

    test('a folder sort overrides the global sort', () async {
      await preferences.setSort(SortBy.titleAsc, null);
      await preferences.setSort(SortBy.dateAsc, 'work');

      expect(preferences.sortFor('work'), SortBy.dateAsc);
      expect(preferences.sortFor('other'), SortBy.titleAsc);
      expect(preferences.sortFor(null), SortBy.titleAsc);
      expect(
          preferences.sortFor(AppConstants.unfiledFolderId), SortBy.titleAsc);
    });

    test('the unfiled sentinel never writes a folder override', () async {
      await preferences.setSort(SortBy.dateAsc, AppConstants.unfiledFolderId);
      expect(settings.settings.folderSorts, isEmpty);
      expect(settings.settings.sortBy, 'dateAsc');
    });

    test('setFolderSort null clears one folder override', () async {
      await preferences.setFolderSort('work', 'titleDesc');
      expect(preferences.folderSort('work'), 'titleDesc');

      await preferences.setFolderSort('work', null);
      expect(preferences.folderSort('work'), isNull);
    });

    test('toggles the visibility flags', () async {
      await preferences.setShowTags(false);
      await preferences.setShowContent(false);
      await preferences.setAlternatingColors(true);
      await preferences.setFabAnimation(false);

      expect(preferences.showTags, isFalse);
      expect(preferences.showContent, isFalse);
      expect(preferences.alternatingColors, isTrue);
      expect(preferences.fabAnimation, isFalse);
    });

    test('setHapticsEnabled false is persisted and read back', () async {
      expect(settings.settings.hapticsEnabled, isTrue);

      await preferences.setHapticsEnabled(false);

      expect(settings.settings.hapticsEnabled, isFalse);
      expect(ViewPreferences(settings).settings.hapticsEnabled, isFalse);
    });

    test('search scope round-trips and falls back to all', () async {
      await preferences.setSearchScope(SearchScope.folder);
      expect(preferences.searchScope, SearchScope.folder);

      await settings.setSearchScope('nonsense');
      expect(preferences.searchScope, SearchScope.all);
    });

    test('selecting a folder only touches memory until persisted', () async {
      preferences.selectedFolderId = 'work';
      expect(preferences.storedFolderSelection, isNull);

      await preferences.persistFolderSelection();
      expect(preferences.storedFolderSelection, 'work');
    });

    test('restoring keeps a stored folder that still exists', () async {
      await settings.setSelectedFolderId('work');
      await preferences.restoreFolderSelection([folder('work')]);
      expect(preferences.selectedFolderId, 'work');
    });

    test('restoring keeps the unfiled sentinel without a folder', () async {
      await settings.setSelectedFolderId(AppConstants.unfiledFolderId);
      await preferences.restoreFolderSelection(const []);
      expect(preferences.selectedFolderId, AppConstants.unfiledFolderId);
    });

    test('restoring clears a stored folder that was deleted', () async {
      await settings.setSelectedFolderId('gone');
      await preferences.restoreFolderSelection([folder('work')]);

      expect(preferences.selectedFolderId, isNull);
      expect(settings.settings.selectedFolderId, isNull);
    });

    test('selectTag trims and lowercases', () {
      preferences.selectTag('  WORK ');
      expect(preferences.selectedTag, 'work');
      preferences.selectTag(null);
      expect(preferences.selectedTag, isNull);
    });

    test('settings exposes the whole persisted snapshot', () async {
      await preferences.setShowTags(false);
      expect(preferences.settings.showTags, isFalse);
    });
  });
}
