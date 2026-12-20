/// Resolves a nullable preference that copyWith can also explicitly clear.
String? _copyNullable(String? value, String? current, bool clear) =>
    clear ? null : (value ?? current);

class Settings {
  Settings({
    this.locale,
    this.showTags = true,
    this.showTagFilter = true,
    this.showContent = true,
    this.alternatingColors = false,
    this.fabAnimation = true,
    this.hapticsEnabled = true,
    this.sortBy = 'dateDesc',
    this.accentColor,
    this.searchScope = 'all',
    this.selectedFolderId,
    this.folderSorts = const <String, String>{},
    this.density = comfortable,
    this.includeArchived = false,
    this.onboardingComplete = false,
    this.swipeHintShown = false,
    this.standaloneTags = const <String>[],
  });

  /// Note list row density values.
  static const String comfortable = 'comfortable';
  static const String compact = 'compact';
  final String? locale;
  final bool showTags;

  /// Whether the home list shows the tag filter chip row.
  final bool showTagFilter;
  final bool showContent;
  final bool alternatingColors;
  final bool fabAnimation;

  /// Light haptic feedback on pin, delete and colour change.
  final bool hapticsEnabled;
  final String sortBy; // 'dateDesc'|'dateAsc'|'titleAsc'|'titleDesc'
  // Hex string e.g. '#8B9A6B'
  final String? accentColor;
  final String searchScope; // 'all'|'folder'

  /// Last folder filter the user selected, restored on the next launch.
  final String? selectedFolderId;

  /// Per-folder sort overrides, keyed by folder id.
  final Map<String, String> folderSorts;

  /// Note list row density: [comfortable] or [compact].
  final String density;

  /// Whether archived notes are shown in the main list and search.
  final bool includeArchived;

  /// Whether the first-run welcome has been dismissed or finished.
  final bool onboardingComplete;

  /// Whether the swipe-to-pin/delete hint has been shown once.
  final bool swipeHintShown;

  /// Tags added in the tag manager that no note carries yet.
  final List<String> standaloneTags;

  /// Sentinel used to explicitly clear the nullable [locale] field via
  /// [copyWith].  Pass `clearLocale: true` to set locale to `null`.
  Settings copyWith({
    String? locale,
    bool clearLocale = false,
    bool? showTags,
    bool? showTagFilter,
    bool? showContent,
    bool? alternatingColors,
    bool? fabAnimation,
    bool? hapticsEnabled,
    String? sortBy,
    String? accentColor,
    String? searchScope,
    bool clearAccentColor = false,
    String? selectedFolderId,
    bool clearSelectedFolder = false,
    Map<String, String>? folderSorts,
    String? density,
    bool? includeArchived,
    bool? onboardingComplete,
    bool? swipeHintShown,
    List<String>? standaloneTags,
  }) {
    return Settings(
      locale: _copyNullable(locale, this.locale, clearLocale),
      showTags: showTags ?? this.showTags,
      showTagFilter: showTagFilter ?? this.showTagFilter,
      showContent: showContent ?? this.showContent,
      alternatingColors: alternatingColors ?? this.alternatingColors,
      fabAnimation: fabAnimation ?? this.fabAnimation,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      sortBy: sortBy ?? this.sortBy,
      accentColor:
          _copyNullable(accentColor, this.accentColor, clearAccentColor),
      searchScope: searchScope ?? this.searchScope,
      selectedFolderId: _copyNullable(
          selectedFolderId, this.selectedFolderId, clearSelectedFolder),
      folderSorts: folderSorts ?? this.folderSorts,
      density: density ?? this.density,
      includeArchived: includeArchived ?? this.includeArchived,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      swipeHintShown: swipeHintShown ?? this.swipeHintShown,
      standaloneTags: standaloneTags ?? this.standaloneTags,
    );
  }
}
