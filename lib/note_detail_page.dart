import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/editor/note_editor_session.dart';
import 'package:fox/editor/note_editor_styles.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/note_export.dart';
import 'package:fox/services/note_links.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/link_dialog.dart';
import 'package:fox/widgets/note_action_bar.dart';
import 'package:fox/widgets/note_broken_view.dart';
import 'package:fox/widgets/note_color_picker_dialog.dart';
import 'package:fox/widgets/note_editor_app_bar.dart';
import 'package:fox/widgets/note_editor_form.dart';
import 'package:fox/widgets/note_folder_picker_dialog.dart';
import 'package:fox/widgets/note_picker_dialog.dart';
import 'package:fox/widgets/note_share_dialog.dart';
import 'package:fox/widgets/tags_dialog.dart';
import 'package:image_picker/image_picker.dart';

class NoteDetailResult {
  const NoteDetailResult({
    this.changed = false,
    this.deleted = false,
    this.openNote,
  });
  final bool changed;
  final bool deleted;

  /// Set when a shared draft chose "Add to existing note". The draft was not
  /// saved, and the owner should open this note with the shared text appended.
  final Note? openNote;
}

class NoteDetailPage extends StatefulWidget {
  const NoteDetailPage({
    required this.controller,
    super.key,
    this.existing,
    this.initialFolderId,
    this.initialTitle,
    this.initialBody,
    this.showToolbar = true,
    this.imagePicker,
    this.linkLauncher,
  });
  final Note? existing;

  /// Folder for a new note, e.g. the active folder filter. Ignored when
  /// [existing] is set.
  final String? initialFolderId;

  /// Prefilled title for a new note, used by share-sheet capture.
  final String? initialTitle;

  /// Prefilled plain-text body for a new note, used by share-sheet capture.
  final String? initialBody;
  final NotesController controller;
  final bool showToolbar;

  /// Test seam; production picks with a plain [ImagePicker].
  final ImagePicker? imagePicker;

  /// Overrides how links are opened. Tests inject one to observe the launch.
  final LinkLauncher? linkLauncher;

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  static const _snackBarDuration = Duration(seconds: 5);

  late final NoteEditorSession _session = NoteEditorSession(
    controller: widget.controller,
    existing: widget.existing,
    initialFolderId: widget.initialFolderId,
    initialTitle: widget.initialTitle,
    initialBody: widget.initialBody,
    showToolbar: widget.showToolbar,
    imagePicker: widget.imagePicker,
  );
  bool _hasPopped = false;

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    try {
      await _session.insertImage(source);
    } catch (e) {
      debugPrint('Fox: image insert failed: $e');
      messenger?.showSnackBar(SnackBar(content: Text(l10n.imageInsertFailed)));
    }
  }

  Future<void> _showTagsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteTagsDialog(
        tags: _session.tags,
        onChanged: _session.setTags,
        suggest: (query, exclude) =>
            widget.controller.suggestTags(query, exclude: exclude),
      ),
    );
  }

  /// Adds, edits, removes or visits the link on the current selection. A visit
  /// goes through `openNoteLink`, so non-web schemes are confirmed first.
  Future<void> _editLink() async {
    final controller = _session.contentController;
    final initial = QuillTextLink.prepare(controller);
    final result = await showDialog<LinkDialogResult>(
      context: context,
      builder: (_) => LinkDialog(initialLink: initial.link),
    );
    if (result == null || !mounted) return;
    if (result.action == LinkEditAction.visit) {
      await _launchLink(result.link);
      return;
    }
    final link = result.action == LinkEditAction.remove ? null : result.link;
    QuillTextLink(_linkText(controller, initial), link).submit(controller);
  }

  /// The full plain text under the link. `QuillTextLink.prepare` returns only
  /// the leaf at the caret, so replacing or removing a link that spans several
  /// leaves would delete the rest of the run.
  String _linkText(QuillController controller, QuillTextLink initial) {
    if (initial.link == null) return initial.text;
    final leaf = controller.document
        .querySegmentLeafNode(controller.selection.start)
        .leaf;
    if (leaf == null) return initial.text;
    final range = getLinkRange(leaf);
    return controller.document
        .getPlainText(range.start, range.end - range.start);
  }

  Future<void> _launchLink(String url) => openNoteLink(
        context: context,
        rawUrl: url,
        launcher: widget.linkLauncher,
      );

  /// Picks an existing note to append the shared draft to. The draft is
  /// dropped without saving and the owner opens the target note instead.
  Future<void> _chooseExistingNote() async {
    final candidates = widget.controller.allNotes
        .where((note) => note.contentStatus != NoteContentStatus.unparseable)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final target = await showDialog<Note>(
      context: context,
      builder: (_) => NotePickerDialog(notes: candidates),
    );
    if (target == null || !mounted) return;

    const codec = NoteContentCodec();
    final body = codec
        .fromDocument(_session.contentController.document)
        .plainText
        .trim();
    if (body.isEmpty) return;

    final appended = codec.appendText(target.content, body);
    final updated = target.copyWith(content: appended.deltaJson);
    final navigator = Navigator.of(context);
    await discardNewDraft(_session);
    if (!mounted) return;
    _popOnce(navigator, NoteDetailResult(openNote: updated));
  }

  Future<void> _showColorPicker() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteColorPickerDialog(
        selected: _session.color,
        onSelected: _session.setColor,
      ),
    );
  }

  Future<void> _showFolderPicker() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteFolderPickerDialog(
        folders: widget.controller.folders,
        selectedFolderId: _session.folderId,
        folderLabel: (folder) => widget.controller.folderPath(folder.id),
        onSelected: _session.setFolder,
      ),
    );
  }

  /// The note as the editor currently stands, so sharing includes unsaved
  /// edits without writing them.
  Note _draftNote() => Note(
        id: widget.existing?.id ?? 'draft',
        title: _session.titleController.text.trim(),
        content: const NoteContentCodec()
            .fromDocument(_session.contentController.document)
            .deltaJson,
        pinned: _session.pinned,
        updatedAt: DateTime.now(),
        tags: _session.tags,
        folderId: _session.folderId,
        color: _session.color,
      );

  Future<void> _showShareOptions() async {
    final format = await showDialog<NoteExportFormat>(
      context: context,
      builder: (context) => const NoteShareFormatDialog(),
    );
    if (format == null || !mounted) return;

    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    // iPad and macOS anchor the share sheet to a rect; the dialog is closed by
    // now, so anchor to the centre of the page.
    final origin = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: 1,
      height: 1,
    );
    try {
      await shareNote(_draftNote(), format, sharePositionOrigin: origin);
    } catch (e) {
      debugPrint('Fox: share failed: $e');
      if (!mounted) return;
      _showMessage(l10n.errorSharingNote(e.toString()), error: true);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDeleteConfirmDialog(context);
    if (confirmed != true || !mounted) return;

    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);

    final result = await _session.delete();
    if (!mounted) return;
    switch (result.outcome) {
      case NoteDeleteOutcome.deleted:
        navigator.pop(const NoteDetailResult(changed: true, deleted: true));
      case NoteDeleteOutcome.cancelled:
        return;
      case NoteDeleteOutcome.failed:
        _showMessage(l10n.errorDeletingNote(result.error.toString()),
            error: true);
    }
  }

  void _showMessage(String text, {bool error = false}) {
    const feedback = FeedbackService();
    if (error) {
      feedback.error(context, text);
    } else {
      feedback.success(context, text);
    }
  }

  void _popOnce(NavigatorState navigator, NoteDetailResult result) {
    if (_hasPopped) return;
    _hasPopped = true;
    if (navigator.mounted) navigator.pop(result);
  }

  Future<void> _saveAndPop() async {
    if (_session.isSaving || _hasPopped) return;

    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);

    final result = await _session.save(
      onTitleOnly: () =>
          const FeedbackService().success(context, l10n.savingTitleOnly),
    );
    if (!mounted) return;

    switch (result.outcome) {
      case NoteSaveOutcome.saved:
        _popOnce(navigator, const NoteDetailResult(changed: true));
      case NoteSaveOutcome.discarded:
        _showMessage(l10n.emptyNoteDiscarded);
        _popOnce(navigator, const NoteDetailResult());
      case NoteSaveOutcome.empty:
        _showMessage(l10n.noteCannotBeEmpty, error: true);
      case NoteSaveOutcome.tooLong:
        _showMessage(l10n.tooLong(AppConstants.maxTitleLength), error: true);
      case NoteSaveOutcome.failed:
        const FeedbackService().error(
          context,
          l10n.errorSavingNote(result.error.toString()),
          retryLabel: l10n.retry,
          onRetry: _saveAndPop,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.existing?.contentStatus == NoteContentStatus.unparseable) {
      return NoteBrokenView(
        rawContent: widget.existing?.content ?? '',
        onBack: () => Navigator.of(context).pop(const NoteDetailResult()),
      );
    }

    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final navigator = Navigator.of(context);
          var timedOut = false;
          try {
            await _saveAndPop().timeout(_snackBarDuration);
          } catch (_) {
            // A save that outlived the timeout is resolved by _saveAndPop; leave
            // the page rather than trapping the user on a stalled write.
            timedOut = true;
          }
          if (timedOut && mounted) {
            _popOnce(navigator, const NoteDetailResult());
          }
        },
        child: Scaffold(
          appBar: NoteEditorAppBar(
            pinned: _session.pinned,
            color: _session.color,
            folderId: _session.folderId,
            showToolbar: _session.showToolbar,
            saved: _session.savedQuietly,
            onBack: _session.isSaving ? null : _saveAndPop,
            onFolder: _showFolderPicker,
            onTags: _showTagsDialog,
            onColor: _showColorPicker,
            onToggleToolbar: _session.toggleToolbar,
            onTogglePin: _session.togglePin,
            onShare: _showShareOptions,
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: NoteActionBar(
            showDelete: widget.existing != null,
            saving: _session.isSaving,
            onDelete: _confirmDelete,
            onSave: _saveAndPop,
          ),
          body: AnimatedContainer(
            key: const ValueKey('note-editor-tint'),
            duration: (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            color: noteEditorTint(context, _session.color),
            child: Column(
              children: [
                if (widget.initialBody != null && widget.existing == null)
                  Material(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.playlist_add),
                      title: Text(
                        AppLocalizations.of(context).addToExistingNote,
                      ),
                      enabled: !_session.isSaving,
                      onTap: _chooseExistingNote,
                    ),
                  ),
                Expanded(
                  child: NoteEditorForm(
                    titleController: _session.titleController,
                    contentController: _session.contentController,
                    showToolbar: _session.showToolbar,
                    autofocusTitle: widget.existing?.title.isEmpty ??
                        _session.titleController.text.isEmpty,
                    autofocusContent: widget.existing?.title.isNotEmpty ??
                        _session.titleController.text.isNotEmpty,
                    imageStore: widget.controller.imageStore,
                    onPickImage: _pickImage,
                    onEditLink: _editLink,
                    onLaunchUrl: _launchLink,
                    contentStyles: noteEditorStyles(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
