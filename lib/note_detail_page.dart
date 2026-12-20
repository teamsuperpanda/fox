import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/editor/note_editor_session.dart';
import 'package:fox/editor/note_editor_styles.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/haptics.dart';
import 'package:fox/services/note_export.dart';
import 'package:fox/services/note_links.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/reminder_scheduler.dart';
import 'package:fox/theme/motion.dart';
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
import 'package:fox/widgets/reminder_dialog.dart';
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
    this.draftChanges = false,
    this.showToolbar = true,
    this.imagePicker,
    this.linkLauncher,
    this.onClosed,
  });
  final Note? existing;

  /// Folder for a new note, e.g. the active folder filter. Ignored when
  /// [existing] is set.
  final String? initialFolderId;

  /// Prefilled title for a new note, used by share-sheet capture.
  final String? initialTitle;

  /// Prefilled plain-text body for a new note, used by share-sheet capture.
  final String? initialBody;

  /// Marks an existing note opened with unsaved appended share text as dirty,
  /// so the first explicit save writes it.
  final bool draftChanges;
  final NotesController controller;
  final bool showToolbar;

  /// Test seam; production picks with a plain [ImagePicker].
  final ImagePicker? imagePicker;

  /// Overrides how links are opened. Tests inject one to observe the launch.
  final LinkLauncher? linkLauncher;

  /// Replaces the route pop when the editor is embedded, e.g. as the tablet
  /// detail pane.
  final void Function(NoteDetailResult result)? onClosed;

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
    draftChanges: widget.draftChanges,
    showToolbar: widget.showToolbar,
    imagePicker: widget.imagePicker,
  );
  bool _hasPopped = false;
  bool _archiving = false;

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

  Future<void> _showColorPicker() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteColorPickerDialog(
        selected: _session.color,
        onSelected: (hex) {
          if (hex != _session.color) {
            lightHaptic(enabled: widget.controller.hapticsEnabled);
          }
          _session.setColor(hex);
        },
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
        remindAt: _session.remindAt,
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

  Future<void> _toggleArchive() async {
    final id = widget.existing?.id;
    if (id == null || _archiving || _session.isSaving || _hasPopped) return;
    _archiving = true;
    final navigator = Navigator.of(context);
    final archived = widget.existing?.archivedAt != null;

    try {
      // Flush open edits first, so a pending autosave cannot land after the
      // archive write and rewrite archivedAt as unset. A clean draft writes
      // nothing, so an untouched note keeps its updatedAt and stays in place
      // on restore.
      if (!await _flushForArchive()) return;

      final writes = widget.controller.mutations.archiveWrites;
      await (archived ? writes.unarchive(id) : writes.archive(id));
      _archiveHaptic();
      if (!mounted) return;
      if (!archived) _showArchiveUndo(id);
      _popOnce(navigator, const NoteDetailResult(changed: true));
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showMessage(
        archived
            ? l10n.errorUnarchivingNote(e.toString())
            : l10n.errorArchivingNote(e.toString()),
        error: true,
      );
    } finally {
      _archiving = false;
    }
  }

  /// A light confirmation tap, gated by the user's haptics setting.
  void _archiveHaptic() =>
      lightHaptic(enabled: widget.controller.hapticsEnabled);

  /// Undo for a note archived from the editor. The snackbar is shown before
  /// the pop so it survives on the root messenger.
  void _showArchiveUndo(String id) {
    final l10n = AppLocalizations.of(context);
    const FeedbackService().undo(
      context,
      message: l10n.noteArchived,
      actionLabel: l10n.undo,
      onUndo: () async {
        try {
          await widget.controller.mutations.archiveWrites.unarchive(id);
          return true;
        } catch (_) {
          return false;
        }
      },
    );
  }

  /// Saves the open edits and reports why they did not save, so an archive
  /// button press never looks dead. Returns whether the archive may go ahead.
  Future<bool> _flushForArchive() async {
    final save = await _session.save();
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context);
    final message = switch (save.outcome) {
      NoteSaveOutcome.saved => null,
      NoteSaveOutcome.discarded => l10n.emptyNoteDiscarded,
      NoteSaveOutcome.empty => l10n.noteCannotBeEmpty,
      NoteSaveOutcome.tooLong => l10n.tooLong(AppConstants.maxTitleLength),
      NoteSaveOutcome.failed => l10n.errorSavingNote(save.error.toString()),
    };
    if (message == null) return true;
    _showMessage(
      message,
      error: save.outcome != NoteSaveOutcome.discarded,
    );
    return false;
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
        lightHaptic(enabled: widget.controller.hapticsEnabled);
        _popOnce(
          navigator,
          const NoteDetailResult(changed: true, deleted: true),
        );
      case NoteDeleteOutcome.cancelled:
        return;
      case NoteDeleteOutcome.failed:
        _showMessage(l10n.errorDeletingNote(result.error.toString()),
            error: true);
    }
  }

  Future<void> _showReminderDialog() async {
    final existing = _session.remindAt;
    final result = await showDialog<ReminderDialogResult>(
      context: context,
      builder: (_) => ReminderDialog(initial: existing),
    );
    if (result == null || !mounted) return;
    switch (result) {
      case ClearReminderResult():
        _session.setRemindAt(null);
        _showMessage(AppLocalizations.of(context).reminderCleared);
      case SetReminderResult(:final at):
        _session.setRemindAt(at);
        await _handleReminderSet(hadReminder: existing != null);
    }
  }

  Future<void> _handleReminderSet({required bool hadReminder}) async {
    final ReminderSetupResult result;
    try {
      result = await widget.controller.reminders.prepareReminder();
    } catch (e) {
      debugPrint('NoteDetailPage: reminder permission check failed: $e');
      return;
    }
    if (!mounted) return;
    unawaited(widget.controller.resyncReminders());
    _reportReminderSetup(result.status, hadReminder: hadReminder);
  }

  void _reportReminderSetup(
    ReminderStatus status, {
    required bool hadReminder,
  }) {
    final l10n = AppLocalizations.of(context);
    if (!status.supported) {
      if (!hadReminder) _showMessage(l10n.reminderSet);
      return;
    }
    if (!status.notificationsEnabled) {
      _showSnackBarWithAction(
        l10n.notificationsOffExplanation,
        actionLabel: l10n.openSettings,
        onAction: _openNotificationSettings,
      );
    } else if (status.exactAlarmsUnavailable) {
      _showSnackBarWithAction(
        l10n.exactAlarmsExplanation,
        actionLabel: l10n.openSettings,
        onAction: _openExactAlarmSettings,
      );
    } else if (!hadReminder) {
      _showMessage(l10n.reminderSet);
    }
  }

  void _showSnackBarWithAction(
    String message, {
    required String actionLabel,
    required Future<void> Function() onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: _snackBarDuration,
          action: SnackBarAction(
            label: actionLabel,
            onPressed: () => unawaited(onAction()),
          ),
        ),
      );
  }

  Future<void> _openNotificationSettings() async {
    try {
      await widget.controller.reminders.openNotificationSettings();
    } catch (e) {
      debugPrint('NoteDetailPage: could not open notification settings: $e');
    }
  }

  Future<void> _openExactAlarmSettings() async {
    try {
      await widget.controller.reminders.openExactAlarmSettings();
    } catch (e) {
      debugPrint('NoteDetailPage: could not open exact alarm settings: $e');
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
    final onClosed = widget.onClosed;
    if (onClosed != null) {
      onClosed(result);
      return;
    }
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
        onBack: () => _popOnce(Navigator.of(context), const NoteDetailResult()),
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
            onTogglePin: () {
              lightHaptic(enabled: widget.controller.hapticsEnabled);
              _session.togglePin();
            },
            onShare: _showShareOptions,
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: NoteActionBar(
            showDelete: widget.existing != null,
            showArchive: widget.existing != null,
            archived: widget.existing?.archivedAt != null,
            saving: _session.isSaving,
            onArchive: _toggleArchive,
            onDelete: _confirmDelete,
            onSave: _saveAndPop,
          ),
          body: AnimatedContainer(
            key: const ValueKey('note-editor-tint'),
            duration: Motion.duration(context, Motion.medium),
            curve: Motion.decelerate,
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
                      onTap: () => _appendSharedDraftToNote(
                        context: context,
                        controller: widget.controller,
                        session: _session,
                        popOnce: _popOnce,
                      ),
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
                    remindAt: _session.remindAt,
                    onReminder: _showReminderDialog,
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

/// Picks an existing note to append the shared draft to. The draft is dropped
/// without saving and the owner opens the target note instead.
Future<void> _appendSharedDraftToNote({
  required BuildContext context,
  required NotesController controller,
  required NoteEditorSession session,
  required void Function(NavigatorState, NoteDetailResult) popOnce,
}) async {
  final candidates = controller.allNotes
      .where((note) =>
          note.id != session.noteId &&
          note.contentStatus != NoteContentStatus.unparseable)
      .toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  final target = await showDialog<Note>(
    context: context,
    builder: (_) => NotePickerDialog(notes: candidates),
  );
  if (target == null || !context.mounted) return;

  final body = const NoteContentCodec()
      .fromDocument(session.contentController.document)
      .plainText
      .trim();
  if (body.isEmpty) return;

  await _applySharedAppend(
    context: context,
    controller: controller,
    draft: session,
    target: target,
    body: body,
    popOnce: popOnce,
  );
}

/// Appends [body] to [target]'s live editor when one is open, otherwise opens
/// a fresh draft built from the stored note.
Future<void> _applySharedAppend({
  required BuildContext context,
  required NotesController controller,
  required NoteEditorSession draft,
  required Note target,
  required String body,
  required void Function(NavigatorState, NoteDetailResult) popOnce,
}) async {
  final navigator = Navigator.of(context);
  final live = findOpenNoteSession(controller, target.id);
  Note? updated;
  if (live != null) {
    await persistPendingEdits(live);
    live.appendSharedText(body);
  } else {
    final appended = const NoteContentCodec().appendText(target.content, body);
    updated = target.copyWith(content: appended.deltaJson);
  }
  await discardNewDraft(draft);
  if (!context.mounted) return;
  popOnce(navigator, NoteDetailResult(openNote: updated));
}

/// The tablet detail pane: the editor for [note], or a hint when none is open.
class NoteDetailPane extends StatelessWidget {
  const NoteDetailPane({
    required this.controller,
    required this.note,
    required this.onClosed,
    this.draft,
    this.revision = 0,
    super.key,
  });

  final NotesController controller;

  /// The note the user picked, kept only for its id.
  final Note? note;

  /// One-shot content opened in place of the stored note, used when a shared
  /// text was appended but not yet saved.
  final Note? draft;

  /// Changes when [draft] reopens the same note, forcing a fresh editor.
  final int revision;
  final ValueChanged<NoteDetailResult> onClosed;

  @override
  Widget build(BuildContext context) {
    // Re-read by id rather than trusting this snapshot: the pane is rebuilt
    // from scratch when the window crosses the breakpoint, and the snapshot
    // taken at tap time would lose every autosaved edit.
    final live = controller.findNote(note?.id);
    final shown = draft ?? live;
    if (shown != null) {
      return NoteDetailPage(
        key: ValueKey('${shown.id}:$revision'),
        controller: controller,
        existing: shown,
        draftChanges: draft != null,
        onClosed: onClosed,
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          AppLocalizations.of(context).selectNoteToEdit,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}
