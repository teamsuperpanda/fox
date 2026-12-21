import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/settings_service.dart';

import 'test_helpers.dart';

class _FailingSettingsService extends SettingsService {
  @override
  Future<void> save(Settings settings) =>
      Future.error(StateError('write failed'));
}

void main() {
  group('SettingsService', () {
    late SettingsService settingsService;

    setUp(() async {
      await hiveTestSetup();
      settingsService = SettingsService();
    });

    tearDown(() async {
      await hiveTestTeardown();
    });

    test('defaults are correct', () {
      expect(settingsService.getLocale(), isNull);
      expect(settingsService.getShowTags(), isTrue);
      expect(settingsService.getShowContent(), isTrue);
      expect(settingsService.getAlternatingColors(), isFalse);
      expect(settingsService.getFabAnimation(), isTrue);
      expect(settingsService.getSortBy(), 'dateDesc');
      expect(settingsService.getSelectedFolderId(), isNull);
      expect(settingsService.getFolderSort('any'), isNull);
    });

    test('settings getter returns the whole stored value', () async {
      await settingsService.save(
        Settings(
          locale: 'fr',
          showTags: false,
          showContent: false,
          alternatingColors: true,
          fabAnimation: false,
          sortBy: 'titleAsc',
          accentColor: '#8B9A6B',
        ),
      );

      final settings = settingsService.settings;
      expect(settings.locale, 'fr');
      expect(settings.showTags, isFalse);
      expect(settings.showContent, isFalse);
      expect(settings.alternatingColors, isTrue);
      expect(settings.fabAnimation, isFalse);
      expect(settings.sortBy, 'titleAsc');
      expect(settings.accentColor, '#8B9A6B');
    });

    test('save replaces the stored value in one write', () async {
      await settingsService.save(Settings(locale: 'fr'));
      await settingsService.save(
        Settings(showTags: false, sortBy: 'titleAsc'),
      );

      expect(settingsService.getShowTags(), isFalse);
      expect(settingsService.getSortBy(), 'titleAsc');
      expect(settingsService.getLocale(), isNull);
    });

    test('a failed write propagates and keeps the old settings', () async {
      final failing = _FailingSettingsService();

      await expectLater(
        failing.setShowTags(false),
        throwsA(isA<StateError>()),
      );

      expect(failing.getShowTags(), isTrue);
    });

    test('getLocale returns null by default', () {
      expect(settingsService.getLocale(), isNull);
    });

    test('setLocale stores and retrieves a locale tag', () async {
      await settingsService.setLocale('fr');
      expect(settingsService.getLocale(), 'fr');
    });

    test('setLocale with country code stores full tag', () async {
      await settingsService.setLocale('pt_PT');
      expect(settingsService.getLocale(), 'pt_PT');
    });

    test('setLocale null clears persisted locale', () async {
      await settingsService.setLocale('de');
      expect(settingsService.getLocale(), 'de');

      await settingsService.setLocale(null);
      expect(settingsService.getLocale(), isNull);
    });

    test('setLocale preserves other settings', () async {
      await settingsService.setShowTags(false);
      await settingsService.setLocale('ja');

      expect(settingsService.getShowTags(), isFalse);
      expect(settingsService.getLocale(), 'ja');
    });

    test('getShowContent returns true by default', () {
      expect(settingsService.getShowContent(), isTrue);
    });

    test('setShowContent persists false', () async {
      await settingsService.setShowContent(false);
      expect(settingsService.getShowContent(), isFalse);
    });

    test('getAlternatingColors returns false by default', () {
      expect(settingsService.getAlternatingColors(), isFalse);
    });

    test('setAlternatingColors persists true', () async {
      await settingsService.setAlternatingColors(true);
      expect(settingsService.getAlternatingColors(), isTrue);
    });

    test('getFabAnimation returns true by default', () {
      expect(settingsService.getFabAnimation(), isTrue);
    });

    test('setFabAnimation persists false', () async {
      await settingsService.setFabAnimation(false);
      expect(settingsService.getFabAnimation(), isFalse);
    });

    test('getSortBy returns dateDesc by default', () {
      expect(settingsService.getSortBy(), 'dateDesc');
    });

    test('setSortBy persists value', () async {
      await settingsService.setSortBy('titleAsc');
      expect(settingsService.getSortBy(), 'titleAsc');
    });

    test('setSelectedFolderId persists and clears the folder filter', () async {
      await settingsService.setSelectedFolderId('folder-1');
      expect(settingsService.getSelectedFolderId(), 'folder-1');

      await settingsService.setSelectedFolderId(null);
      expect(settingsService.getSelectedFolderId(), isNull);
    });

    test('setFolderSort keeps an override per folder', () async {
      await settingsService.setFolderSort('folder-1', 'titleAsc');
      await settingsService.setFolderSort('folder-2', 'dateAsc');

      expect(settingsService.getFolderSort('folder-1'), 'titleAsc');
      expect(settingsService.getFolderSort('folder-2'), 'dateAsc');
      expect(settingsService.getFolderSort('folder-3'), isNull);

      await settingsService.setFolderSort('folder-1', null);
      expect(settingsService.getFolderSort('folder-1'), isNull);
      expect(settingsService.getFolderSort('folder-2'), 'dateAsc');
    });

    test('getShowTags returns true by default', () {
      expect(settingsService.getShowTags(), isTrue);
    });

    test('setShowTags persists false', () async {
      await settingsService.setShowTags(false);
      expect(settingsService.getShowTags(), isFalse);
    });

    test('Settings.copyWith preserves all fields when no args', () {
      final s = Settings(
        locale: 'ko',
        showTags: false,
        showContent: false,
        alternatingColors: true,
        fabAnimation: false,
        hapticsEnabled: false,
        sortBy: 'titleDesc',
        searchScope: 'folder',
        selectedFolderId: 'folder-1',
        folderSorts: const {'folder-1': 'titleAsc'},
      );
      final copy = s.copyWith();
      expect(copy.locale, s.locale);
      expect(copy.showTags, s.showTags);
      expect(copy.showContent, s.showContent);
      expect(copy.alternatingColors, s.alternatingColors);
      expect(copy.fabAnimation, s.fabAnimation);
      expect(copy.hapticsEnabled, s.hapticsEnabled);
      expect(copy.sortBy, s.sortBy);
      expect(copy.searchScope, s.searchScope);
      expect(copy.selectedFolderId, 'folder-1');
      expect(copy.folderSorts, {'folder-1': 'titleAsc'});
    });

    test('getSearchScope returns all by default', () {
      expect(settingsService.getSearchScope(), 'all');
    });

    test('setSearchScope persists the scope', () async {
      await settingsService.setSearchScope('folder');
      expect(settingsService.getSearchScope(), 'folder');

      await settingsService.setSearchScope('all');
      expect(settingsService.getSearchScope(), 'all');
    });

    test('setSearchScope preserves other settings', () async {
      await settingsService.setShowTags(false);
      await settingsService.setSearchScope('folder');

      expect(settingsService.getShowTags(), isFalse);
      expect(settingsService.getSearchScope(), 'folder');
    });

    test('Settings.copyWith clearLocale sets locale to null', () {
      final s = Settings(locale: 'en');
      final cleared = s.copyWith(clearLocale: true);
      expect(cleared.locale, isNull);
    });
  });

  test('falls back to memory with a closed box source', () async {
    final service = SettingsService(boxes: const ClosedBoxSource());

    await service.setShowTags(false);

    expect(service.getShowTags(), isFalse);
  });
}
