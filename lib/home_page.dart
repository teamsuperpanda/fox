import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/archive_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/deep_links.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/settings_page.dart';
import 'package:fox/trash_page.dart';
import 'package:fox/widgets/broken_notes_dialog.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/empty_state.dart';
import 'package:fox/widgets/folder_drop_bar.dart';
import 'package:fox/widgets/folder_icon.dart';
import 'package:fox/widgets/folders_dialog.dart';
import 'package:fox/widgets/note_list.dart';
import 'package:fox/widgets/search_filters_bar.dart';
import 'package:fox/widgets/tags_dialog.dart';
import 'package:provider/provider.dart';

/// The app bar overflow menu, kept out of the permanent actions so the row fits
/// a 360 dp phone with the leading logo in place.
enum _HomeMenuAction { archive, viewOptions }

class HomePage extends StatefulWidget {
  const HomePage({
    required this.controller,
    this.incomingLinks = const Stream.empty(),
    super.key,
  });
  final NotesController controller;

  /// `fox://` links from the OS. Empty by default, so a page that has no link
  /// source never touches the platform channel.
  final Stream<String> incomingLinks;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  static const _searchBreakWidth = 368.0;

  /// Wider than [_searchBreakWidth]: a filtered title is a folder name. With a
  /// 56 dp leading control and six 48 dp actions plus 16 dp of trailing padding,
  /// a 360 dp phone has no room for a centred folder title either.
  static const _filterBreakWidth = 360.0;

  NotesController get controller => widget.controller;
  late AnimationController _animationController;
  late AnimationController _fabController;
  late Animation<double> _fabAnimation;
  bool _isSearching = false;
  bool _reduceMotion = false;
  bool _fabWiggleStarted = false;

  /// The note open in the tablet detail pane, or null when nothing is open.
  Note? _paneNote;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  StreamSubscription<String>? _links;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onChanged);
    _links = widget.incomingLinks.listen(_onIncomingLink);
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

    _searchController.addListener(() {
      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 150), () {
        controller.setSearchTerm(_searchController.text);
      });
    });
    // Kick off the FAB wiggle after the first frame so it doesn't block
    // pumpAndSettle in tests (a repeating animation never "settles").
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fabWiggleStarted = true;
      _syncFabAnimation();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_fabWiggleStarted) _syncFabAnimation();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    unawaited(_links?.cancel());
    controller.removeListener(_onChanged);
    _animationController.dispose();
    _fabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    _syncFabAnimation();
    // The pane only ever shows a live note: once the note is trashed or
    // deleted from the list the editor must not keep writing to it.
    final pane = _paneNote;
    if (pane != null && controller.findNote(pane.id) == null) {
      setState(() => _paneNote = null);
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

  Future<void> _addNote() async {
    // Start the new note in the folder the list is currently filtered to, so
    // it does not vanish from view as soon as it is saved.
    final selected = controller.selectedFolderId;
    final result = await Navigator.of(context).push<NoteDetailResult>(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(
          controller: controller,
          initialFolderId:
              selected == AppConstants.unfiledFolderId ? null : selected,
        ),
      ),
    );
    if (!mounted) return;
    if (result != null && result.changed) {
      if (result.deleted) {
        showUndoDeleteSnackBar(context, controller);
      }
      // A leftover query would hide the note that was just created.
      _clearSearch();
      setState(() {});
    }
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    controller.setSearchTerm('');
    _isSearching = false;
  }

  /// Notes with an editor already on the stack, so a second push for the same
  /// id cannot overwrite the open editor's text on autosave.
  final _openNoteIds = <String>{};

  Future<void> _openNote(Note note) async {
    // A tablet sized window in both directions gets the two pane layout; a
    // landscape phone keeps the pushed editor.
    if (MediaQuery.sizeOf(context).shortestSide >=
        AppConstants.twoPaneBreakWidth) {
      setState(() => _paneNote = note);
      return;
    }
    if (!_openNoteIds.add(note.id)) return;
    try {
      final result = await Navigator.of(context).push<NoteDetailResult>(
        MaterialPageRoute(
          builder: (_) => NoteDetailPage(
            existing: note,
            controller: controller,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null && result.deleted) {
        showUndoDeleteSnackBar(context, controller);
      }
    } finally {
      _openNoteIds.remove(note.id);
    }
  }

  void _closePane(NoteDetailResult result) {
    setState(() => _paneNote = null);
    if (result.deleted) showUndoDeleteSnackBar(context, controller);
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
        case OpenNoteAction(:final note):
          unawaited(_openNote(note));
        case NoteNotFoundAction():
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).noteNotFound)),
          );
      }
    });
    // Flutter does not schedule a frame for a post-frame callback, so an idle
    // page would keep the link waiting until some other interaction drew one.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _moveNote(Note note, String? folderId) async {
    final move = await controller.mutations.moveToFolder(note.id, folderId);
    if (move == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(l10n.noteMoved),
        action: SnackBarAction(
          label: l10n.undo,
          // Undo this move, not whatever moved most recently: snackbars for
          // earlier moves can still be on screen.
          onPressed: () => controller.mutations.undoMove(move),
        ),
      ),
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

  Future<void> _showArchive() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ArchivePage(controller: controller),
      ),
    );
  }

  List<Widget> _buildActions(AppLocalizations l10n) {
    return [
      _buildSearchButton(l10n),
      _buildRepairButton(l10n),
      if (!_isSearching)
        _PermanentActions(
          onTags: _showTagsDialog,
          onFolders: _showFoldersDialog,
          onTrash: _showTrash,
        ),
      _HomeMenuButton(
        onSelected: (action) {
          switch (action) {
            case _HomeMenuAction.archive:
              unawaited(_showArchive());
            case _HomeMenuAction.viewOptions:
              unawaited(_showViewOptions());
          }
        },
      ),
      if (!_isSearching) const _ThemeButton(),
    ];
  }

  Widget _buildSearchButton(AppLocalizations l10n) {
    return [
      if (_isSearching)
        IconButton(
          icon: const Icon(Icons.clear),
          tooltip: l10n.clearSearch,
          onPressed: () => setState(_clearSearch),
        )
      else
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) => IconButton(
            icon: const Icon(Icons.search),
            tooltip: l10n.search,
            onPressed: !controller.hasNotes
                ? null
                : () {
                    setState(() => _isSearching = true);
                  },
          ),
        ),
    ].single;
  }

  Widget _buildRepairButton(AppLocalizations l10n) {
    return [
      AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          if (controller.brokenNotes.isEmpty) {
            return const SizedBox.shrink();
          }
          return IconButton(
            icon: const Icon(Icons.report_outlined),
            tooltip: l10n.repairNotes,
            onPressed: _showBrokenNotes,
          );
        },
      ),
    ].single;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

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
                  final width = MediaQuery.sizeOf(context).width;
                  final filter = _folderFilterTitle(l10n);
                  // The folder name needs more room than the constant title
                  // because the leading icon and six actions sit either side.
                  final limit =
                      filter == null ? _searchBreakWidth : _filterBreakWidth;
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
              turns:
                  Tween<double>(begin: 0, end: 1).animate(_animationController),
              child: Image.asset('assets/images/icon/icon.png', cacheWidth: 64),
            ),
          ),
        ),
        actions: _buildActions(l10n),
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
              if (controller.tagCounts.isNotEmpty)
                Semantics(
                  label: l10n.tagFilter,
                  child: SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final entry in controller.tagCounts.entries)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text('${entry.key} (${entry.value})'),
                              selected: controller.selectedTag == entry.key,
                              onSelected: (selected) => controller
                                  .setSelectedTag(selected ? entry.key : null),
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
                                  color: Theme.of(context).colorScheme.primary,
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
                    ? EmptyState(
                        isSearching:
                            _isSearching || controller.searchTerm.isNotEmpty,
                        hasActiveFilters: controller.filters.isActive,
                        allArchived: !controller.includeArchived &&
                            controller.allNotes.isNotEmpty &&
                            controller.allNotes
                                .every((note) => note.archivedAt != null),
                        onViewArchive: () => unawaited(_showArchive()),
                      )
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
                  onClosed: _closePane,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The app bar overflow menu as one action, kept out of the permanent row.
class _HomeMenuButton extends StatelessWidget {
  const _HomeMenuButton({required this.onSelected});

  final ValueChanged<_HomeMenuAction> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_HomeMenuAction>(
      icon: const Icon(Icons.more_vert),
      onSelected: onSelected,
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _HomeMenuAction.archive,
          child: Text(l10n.archivedNotes),
        ),
        PopupMenuItem(
          value: _HomeMenuAction.viewOptions,
          child: Text(l10n.viewOptions),
        ),
      ],
    );
  }
}

/// Tags, folders and trash, hidden while search is open so the field gets
/// their width: at 360 dp the six permanent actions leave none of it.
class _PermanentActions extends StatelessWidget {
  const _PermanentActions({
    required this.onTags,
    required this.onFolders,
    required this.onTrash,
  });

  final VoidCallback onTags;
  final VoidCallback onFolders;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: l10n.manageTags,
          child: IconButton(
            icon: const Icon(Icons.label_outline),
            onPressed: onTags,
            tooltip: l10n.manageTags,
          ),
        ),
        Semantics(
          label: l10n.folders,
          child: IconButton(
            icon: const Icon(Icons.folder_outlined),
            onPressed: onFolders,
            tooltip: l10n.folders,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: onTrash,
          tooltip: l10n.trash,
        ),
      ],
    );
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 16),
      child: IconButton(
        icon: Icon(context.watch<ThemeProvider>().getThemeIcon()),
        onPressed: () async {
          final saved = await context.read<ThemeProvider>().toggleTheme();
          if (!saved && context.mounted) {
            const FeedbackService().error(context, l10n.saveFailed);
          }
        },
        tooltip: l10n.toggleTheme,
      ),
    );
  }
}
