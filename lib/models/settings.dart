class Settings {
  Settings({
    this.locale,
    this.showTags = true,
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
    this.lastSeenVersion,
  });

  /// Note list row density values.
  static const String comfortable = 'comfortable';
  static const String compact = 'compact';
  final String? locale;
  final bool showTags;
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

  /// App version whose changelog was last shown, so updates show what is new.
  final String? lastSeenVersion;

  /// Sentinel used to explicitly clear the nullable [locale] field via
  /// [copyWith].  Pass `clearLocale: true` to set locale to `null`.
  Settings copyWith({
    String? locale,
    bool clearLocale = false,
    bool? showTags,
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
    String? lastSeenVersion,
  }) {
    return Settings(
      locale: clearLocale ? null : (locale ?? this.locale),
      showTags: showTags ?? this.showTags,
      showContent: showContent ?? this.showContent,
      alternatingColors: alternatingColors ?? this.alternatingColors,
      fabAnimation: fabAnimation ?? this.fabAnimation,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      sortBy: sortBy ?? this.sortBy,
      accentColor: clearAccentColor ? null : (accentColor ?? this.accentColor),
      searchScope: searchScope ?? this.searchScope,
      selectedFolderId: clearSelectedFolder
          ? null
          : (selectedFolderId ?? this.selectedFolderId),
      folderSorts: folderSorts ?? this.folderSorts,
      density: density ?? this.density,
      includeArchived: includeArchived ?? this.includeArchived,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      swipeHintShown: swipeHintShown ?? this.swipeHintShown,
      lastSeenVersion: lastSeenVersion ?? this.lastSeenVersion,
    );
  }
}
