import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/broken_notes_dialog.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/empty_state.dart';
import 'package:fox/widgets/folder_drop_bar.dart';
import 'package:fox/widgets/folders_dialog.dart';
import 'package:fox/widgets/note_list.dart';
import 'package:fox/widgets/tags_dialog.dart';
import 'package:fox/widgets/view_options_sheet.dart';
import 'package:provider/provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({required this.controller, super.key});
  final NotesController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  static const _searchBreakWidth = 320.0;

  NotesController get controller => widget.controller;
  late AnimationController _animationController;
  late AnimationController _fabController;
  late Animation<double> _fabAnimation;
  bool _isSearching = false;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onChanged);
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
      if (mounted && controller.fabAnimation) {
        _fabController.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    controller.removeListener(_onChanged);
    _animationController.dispose();
    _fabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    if (controller.fabAnimation) {
      if (!_fabController.isAnimating) {
        _fabController.repeat(reverse: true);
      }
    } else {
      if (_fabController.isAnimating) {
        _fabController.stop();
      }
      // Force neutral position (0 degrees). Tween is -0.05 to 0.05. Neutral is 0.0, which is t=0.5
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

  Future<void> _openNote(Note note) async {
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
  }

  Future<void> _moveNote(Note note, String? folderId) async {
    final move = await controller.moveToFolder(note.id, folderId);
    if (move == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(l10n.noteMoved),
        action: SnackBarAction(
          label: l10n.undo,
          // Undo this move, not whatever moved most recently: snackbars for
          // earlier moves can still be on screen.
          onPressed: () => controller.undoMove(move),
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
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) => ViewOptionsSheet(
        controller: controller,
        accentColorOptions: accentColorOptions,
      ),
    );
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
                  if (MediaQuery.of(context).size.width <= _searchBreakWidth) {
                    return const SizedBox.shrink();
                  }
                  final activeFilter = controller.selectedFolderId == null
                      ? null
                      : controller.selectedFolderId ==
                              AppConstants.unfiledFolderId
                          ? l10n.unfiled
                          : controller
                                  .getFolderName(controller.selectedFolderId) ??
                              l10n.unknown;
                  return Text(activeFilter ?? l10n.appTitle);
                },
              ),
        centerTitle: true,
        leading: GestureDetector(
          onTap: _toggleRotation,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: RotationTransition(
              turns:
                  Tween<double>(begin: 0, end: 1).animate(_animationController),
              child: Image.asset('assets/images/icon/icon.png', cacheWidth: 64),
            ),
          ),
        ),
        actions: [
          if (_isSearching)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () => setState(_clearSearch),
            )
          else
            Semantics(
              label: l10n.search,
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) => IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: !controller.hasNotes
                      ? null
                      : () {
                          setState(() => _isSearching = true);
                        },
                ),
              ),
            ),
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
          Semantics(
            label: l10n.manageTags,
            child: IconButton(
              icon: const Icon(Icons.label_outline),
              onPressed: _showTagsDialog,
              tooltip: l10n.manageTags,
            ),
          ),
          Semantics(
            label: l10n.folders,
            child: IconButton(
              icon: const Icon(Icons.folder_outlined),
              onPressed: _showFoldersDialog,
              tooltip: l10n.folders,
            ),
          ),
          Semantics(
            label: l10n.viewOptions,
            child: IconButton(
              icon: const Icon(Icons.tune),
              onPressed: _showViewOptions,
              tooltip: l10n.viewOptions,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Semantics(
              label: l10n.toggleTheme,
              child: IconButton(
                icon: Icon(context.watch<ThemeProvider>().getThemeIcon()),
                onPressed: () {
                  unawaited(context.read<ThemeProvider>().toggleTheme());
                },
                tooltip: l10n.toggleTheme,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Semantics(
        label: l10n.addNote,
        child: AnimatedBuilder(
          animation: _fabAnimation,
          builder: (context, child) => Transform.rotate(
            angle: _fabAnimation.value,
            child: child,
          ),
          child: FloatingActionButton(
            onPressed: _addNote,
            child: const Icon(Icons.add),
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          if (controller.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          final notes = controller.notes;
          return Column(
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
                          onPressed: () =>
                              unawaited(controller.setSelectedFolder(null)),
                        ),
                        const SizedBox(width: 8),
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
                          onPressed: () =>
                              unawaited(controller.setSelectedFolder(null)),
                          icon: Icon(
                            Icons.close,
                            size: 16,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          tooltip: l10n.clearFolderFilter,
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: notes.isEmpty
                    ? EmptyState(
                        isSearching:
                            _isSearching || controller.searchTerm.isNotEmpty,
                      )
                    : NoteList(
                        controller: controller,
                        notes: notes,
                        onNoteTap: _openNote,
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
