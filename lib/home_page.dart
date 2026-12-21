import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/archive_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/deep_links.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/share_capture.dart';
import 'package:fox/settings_page.dart';
import 'package:fox/trash_page.dart';
import 'package:fox/widgets/broken_notes_dialog.dart';
import 'package:fox/widgets/changelog_flow.dart';
import 'package:fox/widgets/empty_state.dart';
import 'package:fox/widgets/folder_drop_bar.dart';
import 'package:fox/widgets/folder_icon.dart';
import 'package:fox/widgets/folders_dialog.dart';
import 'package:fox/widgets/home_actions_menu.dart';
import 'package:fox/widgets/note_list.dart';
import 'package:fox/widgets/search_filters_bar.dart';
import 'package:fox/widgets/tags_dialog.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.controller,
    this.incomingLinks = const Stream.empty(),
    this.incomingShares = const Stream.empty(),
    this.notificationLinks = const Stream.empty(),
    super.key,
  });
  final NotesController controller;

  /// `fox://` links from the OS. Empty by default, so a page that has no link
  /// source never touches the platform channel.
  final Stream<String> incomingLinks;

  /// Share-sheet payloads from the OS. Empty by default, so a page that has no
  /// share source never touches the platform channel.
  final Stream<SharePayload> incomingShares;

  /// `fox://note/<id>` payloads from reminder notification taps, handled by
  /// the same deep-link path as incoming OS links.
  final Stream<String> notificationLinks;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _searchBreakWidth = 368.0;

  /// Wider than [_searchBreakWidth]: a filtered title is a folder name. With a
  /// 56 dp leading control and eight 48 dp actions, a 360 dp phone has no room
  /// for a centred folder title either.
  static const _filterBreakWidth = 360.0;

  /// At or below this width the app bar pins Search/Clear and Theme as icons
  /// beside a single overflow menu. Above it the full action row renders as
  /// icons; each 48 dp action plus the 56 dp leading control and 32 dp slack
  /// needs 48 dp more, so the threshold follows the visible action count.
  static const double _leadingAndSlack = 88;
  static const double _actionWidth = 48;

  double _actionsBreakWidth(bool hasBrokenNotes) =>
      _leadingAndSlack + (hasBrokenNotes ? 9 : 8) * _actionWidth;

  NotesController get controller => widget.controller;
  late AnimationController _animationController;
  late AnimationController _fabController;
  late Animation<double> _fabAnimation;
  bool _isSearching = false;
  bool _reduceMotion = false;
  final ChangelogFlow _changelogFlow = ChangelogFlow();
  bool _fabWiggleStarted = false;
  bool _swipeHintShown = false;

  /// The note open in the tablet detail pane, or null when nothing is open.
  Note? _paneNote;

  /// One-shot content for the pane, used when "Add to existing note" opens a
  /// note with an unsaved appended body.
  Note? _paneDraft;

  /// Bumped when an appended share reopens the pane note, so the editor is
  /// rebuilt with the new body instead of keeping the old session content.
  int _paneRevision = 0;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  StreamSubscription<String>? _links;
  StreamSubscription<SharePayload>? _shares;
  StreamSubscription<String>? _notificationLinks;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller.addListener(_onChanged);
    _links = widget.incomingLinks.listen(_onIncomingLink);
    _shares = widget.incomingShares.listen(_onIncomingShare);
    _notificationLinks = widget.notificationLinks.listen(_onIncomingLink);
    _initAnimations();
    _initSearch();
    // Kick off the FAB wiggle after the first frame so it doesn't block
    // pumpAndSettle in tests (a repeating animation never "settles").
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fabWiggleStarted = true;
      _syncFabAnimation();
      _maybeShowSwipeHint();
    });
  }

  void _initAnimations() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    // subtle slow wiggle for the FAB
    _fabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fabAnimation = Tween<double>(begin: -0.05, end: 0.05).animate(
      CurvedAnimation(parent: _fabController, curve: Curves.easeInOut),
    );
    // Rest upright. The tween spans -0.05 to 0.05 rad, so 0 rad is 0.5. Without
    // this the FAB stays tilted at -0.05 rad when the animation is disabled.
    _fabController.value = 0.5;
  }

  void _initSearch() {
    _searchController.addListener(() {
      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 150), () {
        controller.setSearchTerm(_searchController.text);
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_fabWiggleStarted) _syncFabAnimation();
    // The hint only shows while this route is current, so a route change (the
    // welcome closing, an editor popping) is when it can finally appear. The
    // callback runs after the frame because it shows a snackbar.
    if (_fabWiggleStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeShowSwipeHint();
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    unawaited(_links?.cancel());
    unawaited(_shares?.cancel());
    unawaited(_notificationLinks?.cancel());
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_onChanged);
    _animationController.dispose();
    _fabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(controller.resyncReminders());
    }
  }

  void _onChanged() {
    if (!mounted) return;
    _syncFabAnimation();
    // The onboarding flag flips while the welcome is open, and the first frame
    // ran before it did, so the hint has to be tried again here.
    _maybeShowSwipeHint();
    // The pane only ever shows a live note: once the note is trashed or
    // deleted from the list the editor must not keep writing to it.
    final pane = _paneNote;
    if (pane != null && controller.findNote(pane.id) == null) {
      setState(() {
        _paneNote = null;
        _paneDraft = null;
      });
    }
  }

  /// The active folder filter as a display name, or null when unfiltered.
  String? _folderFilterTitle(AppLocalizations l10n) {
    final id = controller.selectedFolderId;
    if (id == null) return null;
    if (id == AppConstants.unfiledFolderId) return l10n.unfiled;
    return controller.getFolderName(id) ?? l10n.unknown;
  }

  /// Clears the folder filter. The controller rolls a failed settings write
  /// back and rethrows, so the error is caught here rather than escaping as an
  /// uncaught async error from an `unawaited` handler.
  Future<void> _clearFolderFilter() async {
    try {
      await controller.setSelectedFolder(null);
    } catch (e) {
      debugPrint('HomePage: failed to persist the folder filter: $e');
    }
  }

  /// Runs the decorative FAB wiggle only when the user allows animation.
  ///
  /// `MediaQuery.disableAnimationsOf` is true when the platform asks for
  /// reduced motion, and the view option switches it off independently.
  void _syncFabAnimation() {
    if (controller.fabAnimation && !_reduceMotion) {
      if (!_fabController.isAnimating) {
        _fabController.repeat(reverse: true);
      }
    } else {
      if (_fabController.isAnimating) {
        _fabController.stop();
      }
      // Force neutral position (0 degrees). Tween is -0.05 to 0.05.
      // Neutral is 0.0, which is t=0.5.
      _fabController.value = 0.5;
    }
  }

  void _toggleRotation() {
    if (_animationController.value > 0) {
      _animationController.reverse(from: 1);
    } else {
      _animationController.forward(from: 0);
    }
  }

  Future<void> _addNote({String? initialTitle, String? initialBody}) async {
    // Start the new note in the folder the list is currently filtered to, so
    // it does not vanish from view as soon as it is saved.
    final selected = controller.selectedFolderId;
    final result = await Navigator.of(context).push<NoteDetailResult>(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(
          controller: controller,
          initialFolderId:
              selected == AppConstants.unfiledFolderId ? null : selected,
          initialTitle: initialTitle,
          initialBody: initialBody,
        ),
      ),
    );
    if (!mounted) return;
    final openNote = result?.openNote;
    if (openNote != null) {
      await _openNote(openNote, pendingDraft: true);
      return;
    }
    if (result != null && result.changed) {
      // A leftover query would hide the note that was just created.
      _clearSearch();
      setState(() {});
      _maybeShowSwipeHint();
    }
  }

  /// Shows the swipe hint once, after the welcome, when there is a note to
  /// swipe. Each dismissal is persisted so it never nags again.
  void _maybeShowSwipeHint() {
    // Also registers a dependency, so the hint is retried when this route
    // becomes current again (see [didChangeDependencies]).
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (_swipeHintShown || !controller.hasNotes) return;
    if (!controller.onboardingComplete || controller.swipeHintShown) return;
    _swipeHintShown = true;
    final l10n = AppLocalizations.of(context);
    const FeedbackService().action(
      context,
      message: l10n.swipeHint,
      actionLabel: l10n.gotIt,
      onAction: _noop,
    );
    unawaited(_markSwipeHintShown());
  }

  /// Records the hint as shown. A failed write is caught here rather than
  /// escaping as an uncaught async error, the same way [_clearFolderFilter]
  /// handles a failed settings write.
  Future<void> _markSwipeHintShown() async {
    try {
      await controller.markSwipeHintShown();
    } catch (e) {
      debugPrint('HomePage: failed to persist the swipe hint: $e');
    }
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    controller.setSearchTerm('');
    _isSearching = false;
  }

  /// Filters the list to pinned notes and closes search, so an old query cannot
  /// hide the pinned notes the shortcut asks for.
  void _showPinned() {
    _clearSearch();
    controller.setFilters(controller.filters.copyWith(pinnedOnly: true));
    setState(() => _isSearching = false);
  }

  /// Notes with an editor already on the stack, so a second push for the same
  /// id cannot overwrite the open editor's text on autosave.
  final _openNoteIds = <String>{};

  /// The pushed editor route for each open note, so an appended share can
  /// replace the stale editor with one showing the new content.
  final _openNoteRoutes = <String, Route<NoteDetailResult>>{};

  Future<void> _openNote(Note note, {bool pendingDraft = false}) async {
    // A tablet sized window in both directions gets the two pane layout; a
    // landscape phone keeps the pushed editor.
    if (MediaQuery.sizeOf(context).shortestSide >=
        AppConstants.twoPaneBreakWidth) {
      _openNoteInPane(note, pendingDraft: pendingDraft);
      return;
    }
    final openRoute = _openNoteRoutes[note.id];
    if (_openNoteIds.contains(note.id)) {
      if (!pendingDraft) return;
      if (openRoute != null) Navigator.of(context).removeRoute(openRoute);
    }
    _openNoteIds.add(note.id);
    final route = MaterialPageRoute<NoteDetailResult>(
      builder: (_) => NoteDetailPage(
        existing: note,
        controller: controller,
        draftChanges: pendingDraft,
      ),
    );
    _openNoteRoutes[note.id] = route;
    try {
      await Navigator.of(context).push<NoteDetailResult>(route);
    } finally {
      if (identical(_openNoteRoutes[note.id], route)) {
        _openNoteRoutes.remove(note.id);
        _openNoteIds.remove(note.id);
      }
    }
  }

  void _openNoteInPane(Note note, {bool pendingDraft = false}) {
    setState(() {
      _paneNote = note;
      if (pendingDraft) {
        _paneDraft = note;
        _paneRevision++;
      }
    });
    if (!pendingDraft) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _paneDraft = null);
    });
  }

  void _closePane(NoteDetailResult result) {
    setState(() {
      _paneNote = null;
      _paneDraft = null;
    });
  }

  /// Opens the route a `fox://` link asks for. Deferred to the next frame
  /// because a cold-start link arrives before this page has a Navigator.
  void _onIncomingLink(String link) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = parseFoxLink(link);
      if (route == null) return;
      switch (resolveFoxAction(route, controller)) {
        case OpenNewNoteAction():
          unawaited(_addNote());
        case OpenSearchAction():
          setState(() => _isSearching = true);
        case OpenPinnedAction():
          _showPinned();
        case OpenNoteAction(:final note):
          unawaited(_openNote(note));
        case NoteNotFoundAction():
          const FeedbackService().message(
            context,
            AppLocalizations.of(context).noteNotFound,
          );
      }
    });
    // Flutter does not schedule a frame for a post-frame callback, so an idle
    // page would keep the link waiting until some other interaction drew one.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Opens the editor prefilled from a share-sheet payload. Deferred to the
  /// next frame for the same reason as a link: a cold-start share arrives
  /// before this page has a Navigator.
  void _onIncomingShare(SharePayload payload) {
    final draft = shareDraftFromPayload(payload);
    if (draft == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_addNote(initialTitle: draft.title, initialBody: draft.body));
    });
    // Flutter does not schedule a frame for a post-frame callback, so an idle
    // page would keep the share waiting until some other interaction drew one.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _moveNote(Note note, String? folderId) async {
    final move = await controller.mutations.moveToFolder(note.id, folderId);
    if (move == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    const FeedbackService().action(
      context,
      message: l10n.noteMoved,
      actionLabel: l10n.undo,
      // Undo this move, not whatever moved most recently: snackbars for
      // earlier moves can still be on screen.
      onAction: () => controller.mutations.undoMove(move),
    );
  }

  Future<void> _showFoldersDialog() async {
    await showDialog(
      context: context,
      builder: (context) => FoldersDialog(controller: controller),
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _showBrokenNotes() async {
    await showBrokenNotesDialog(context, controller);
  }

  Future<void> _showTagsDialog() async {
    await showDialog(
      context: context,
      builder: (context) => TagsDialog(controller: controller),
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _showViewOptions() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SettingsPage(controller: controller),
      ),
    );
  }

  Future<void> _showTrash() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TrashPage(controller: controller),
      ),
    );
  }

  /// The empty list state. Search and filter empties carry the action that
  /// clears them; a plain empty dashboard leaves the FAB as the only add
  /// affordance, and an all-archived list offers the archive itself.
  Widget _emptyState(AppLocalizations l10n) {
    final searching = _isSearching || controller.searchTerm.isNotEmpty;
    final filtered = controller.filters.isActive;
    return EmptyState(
      isSearching: searching,
      hasActiveFilters: filtered,
      isEmptyFolder: !searching &&
          !filtered &&
          controller.selectedFolderId != null &&
          controller.selectedFolderId != AppConstants.unfiledFolderId,
      allArchived: !controller.includeArchived &&
          controller.allNotes.isNotEmpty &&
          controller.allNotes.every((note) => note.archivedAt != null),
      actionLabel: searching
          ? l10n.clearSearch
          : filtered
              ? l10n.showAllNotes
              : null,
      // The FAB is the single add-note affordance on an empty dashboard, so
      // only search and filter empties need an action here.
      onAction: searching
          ? () => _onEmptyStateAction(filtered)
          : filtered
              ? controller.clearFilters
              : null,
      onViewArchive: () => unawaited(_showArchive()),
    );
  }

  void _onEmptyStateAction(bool filtered) {
    setState(() {
      _clearSearch();
      if (filtered) controller.clearFilters();
    });
  }

  Future<void> _showArchive() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ArchivePage(controller: controller),
      ),
    );
  }

  /// The Search/Clear action, shared by the pinned narrow button and the wide
  /// icon row so both layouts agree.
  HomeAction _searchAction(AppLocalizations l10n) => _isSearching
      ? _action(Icons.clear, l10n.clearSearch, () => setState(_clearSearch))
      : _action(
          Icons.search,
          l10n.search,
          () => setState(() => _isSearching = true),
          enabled: controller.hasNotes,
        );

  HomeAction _themeAction(AppLocalizations l10n, IconData themeIcon) =>
      _action(themeIcon, l10n.toggleTheme, _toggleTheme);

  /// The actions that live in the overflow menu on a narrow bar. Search/Clear
  /// and Theme are pinned as buttons there, so they are excluded here.
  List<HomeAction> _menuActions(AppLocalizations l10n) => [
        if (controller.brokenNotes.isNotEmpty)
          _action(Icons.report_outlined, l10n.repairNotes, _showBrokenNotes),
        _action(Icons.label_outline, l10n.manageTags, _showTagsDialog),
        _action(Icons.folder_outlined, l10n.folders, _showFoldersDialog),
        _action(Icons.delete_outline, l10n.trash, _showTrash),
        _action(Icons.archive_outlined, l10n.archivedNotes, _showArchive),
        _action(Icons.tune, l10n.viewOptions, _showViewOptions),
        _action(
          Icons.campaign_outlined,
          l10n.whatsNew,
          () => unawaited(_changelogFlow.show(context)),
        ),
        _action(
          Icons.code,
          l10n.github,
          () => unawaited(_openRepository()),
        ),
      ];

  Future<void> _openRepository() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(AppInfo.repositoryUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('HomePage: could not open the repository link: $error');
    }
    if (!opened && mounted) {
      const FeedbackService()
          .message(context, l10n.linkOpenFailed, messenger: messenger);
    }
  }

  /// Every action in the wide icon row, in reading order.
  List<HomeAction> _wideActions(
    AppLocalizations l10n,
    IconData themeIcon,
  ) =>
      [
        _searchAction(l10n),
        ..._menuActions(l10n),
        _themeAction(l10n, themeIcon),
      ];

  void _toggleTheme() {
    context.read<ThemeProvider>().toggleTheme();
  }

  /// The app bar actions: pinned Search/Clear and Theme icons plus an overflow
  /// menu on a narrow bar, or the full icon row above the action threshold, so
  /// both layouts offer the same actions.
  ///
  /// Rebuilt on every controller change so a note imported or broken after
  /// the last build updates the enabled Search button and the Repair entry is
  /// added lazily when the overflow menu opens.
  List<Widget> _appBarActions(
    BuildContext context,
    AppLocalizations l10n,
    IconData themeIcon,
    double width,
  ) {
    return [
      AnimatedBuilder(
        animation: controller,
        builder: (context, _) =>
            width <= _actionsBreakWidth(controller.brokenNotes.isNotEmpty)
                ? _narrowActions(l10n, themeIcon)
                : _wideIconRow(l10n, themeIcon),
      ),
    ];
  }

  Widget _narrowActions(AppLocalizations l10n, IconData themeIcon) {
    final search = _searchAction(l10n);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(search.icon),
          tooltip: search.label,
          onPressed: search.enabled ? search.onSelected : null,
        ),
        IconButton(
          icon: Icon(themeIcon),
          tooltip: l10n.toggleTheme,
          onPressed: _toggleTheme,
        ),
        HomeActionsMenu(
          actions: () => _menuActions(l10n),
          tooltip: l10n.moreActions,
        ),
      ],
    );
  }

  Widget _wideIconRow(AppLocalizations l10n, IconData themeIcon) {
    final actions = _wideActions(l10n, themeIcon);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final action in actions)
          IconButton(
            icon: Icon(action.icon),
            tooltip: action.label,
            onPressed: action.enabled ? action.onSelected : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeIcon = context.watch<ThemeProvider>().getThemeIcon();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Scaffold(
          appBar: AppBar(
            title: _isSearching
                ? Semantics(
                    label: l10n.searchNotes,
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: l10n.search,
                        border: InputBorder.none,
                      ),
                    ),
                  )
                : AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) {
                      final filter = _folderFilterTitle(l10n);
                      // The folder name needs more room than the constant
                      // title because the leading control and actions sit
                      // either side, and the pane can be narrower than the
                      // screen in two-pane layouts.
                      final limit = filter == null
                          ? _searchBreakWidth
                          : _filterBreakWidth;
                      if (width <= limit) return const SizedBox.shrink();
                      return Text(
                        filter ?? l10n.appTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    },
                  ),
            centerTitle: true,
            leading: GestureDetector(
              excludeFromSemantics: true,
              onTap: _toggleRotation,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 16),
                child: RotationTransition(
                  turns: Tween<double>(begin: 0, end: 1)
                      .animate(_animationController),
                  child: Image.asset(
                    'assets/images/icon/icon.png',
                    cacheWidth: 64,
                  ),
                ),
              ),
            ),
            actions: _appBarActions(context, l10n, themeIcon, width),
          ),
          floatingActionButton: AnimatedBuilder(
            animation: _fabAnimation,
            builder: (context, child) => Transform.rotate(
              angle: _fabAnimation.value,
              child: child,
            ),
            child: FloatingActionButton(
              onPressed: _addNote,
              tooltip: l10n.addNote,
              child: const Icon(Icons.add),
            ),
          ),
          body: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              if (controller.loading) {
                return const Center(child: CircularProgressIndicator());
              }
              final notes = controller.notes;
              final selectedFolder =
                  controller.findFolder(controller.selectedFolderId);
              final list = Column(
                children: [
                  FolderDropBar(
                    controller: controller,
                    onMove: _moveNote,
                  ),
                  // Tag filter chip row
                  if (controller.showTagFilter &&
                      controller.filterTagCounts.isNotEmpty)
                    Semantics(
                      label: l10n.tagFilter,
                      child: SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final entry
                                in controller.filterTagCounts.entries)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text('${entry.key} (${entry.value})'),
                                  selected: controller.selectedTag == entry.key,
                                  onSelected: (selected) =>
                                      controller.setSelectedTag(
                                          selected ? entry.key : null),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  // Folder filter chip bar
                  if (controller.selectedFolderId != null)
                    Semantics(
                      label: l10n.folderFilter,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            ActionChip(
                              label: Text(l10n.allNotes),
                              visualDensity: VisualDensity.compact,
                              onPressed: _clearFolderFilter,
                            ),
                            const SizedBox(width: 8),
                            if (selectedFolder != null)
                              FolderIcon(
                                selectedFolder,
                                size: 16,
                                fallbackColor:
                                    Theme.of(context).colorScheme.primary,
                              )
                            else
                              Icon(
                                Icons.folder,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                controller.selectedFolderId ==
                                        AppConstants.unfiledFolderId
                                    ? l10n.unfiled
                                    : controller.getFolderName(
                                          controller.selectedFolderId,
                                        ) ??
                                        l10n.unknown,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: _clearFolderFilter,
                              icon: Icon(
                                Icons.close,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              tooltip: l10n.clearFolderFilter,
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_isSearching ||
                      controller.searchTerm.isNotEmpty ||
                      controller.filters.isActive)
                    SearchFiltersBar(controller: controller),
                  Expanded(
                    child: notes.isEmpty
                        ? _emptyState(l10n)
                        : NoteList(
                            controller: controller,
                            notes: notes,
                            onNoteTap: _openNote,
                          ),
                  ),
                ],
              );
              if (MediaQuery.sizeOf(context).shortestSide <
                  AppConstants.twoPaneBreakWidth) {
                return list;
              }
              return Row(
                children: [
                  Expanded(flex: 2, child: list),
                  const VerticalDivider(width: 1),
                  Expanded(
                    flex: 3,
                    child: NoteDetailPane(
                      controller: controller,
                      note: _paneNote,
                      draft: _paneDraft,
                      revision: _paneRevision,
                      onClosed: _closePane,
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

HomeAction _action(
  IconData icon,
  String label,
  VoidCallback onSelected, {
  bool enabled = true,
}) =>
    HomeAction(
      icon: icon,
      label: label,
      onSelected: onSelected,
      enabled: enabled,
    );

Future<void> _noop() => Future<void>.value();
