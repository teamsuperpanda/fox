import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';

/// Shows a confirmation dialog for deleting a note.
///
/// Returns `true` if the user confirms, `false` or `null` otherwise.
Future<bool?> showDeleteConfirmDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(l10n.deleteNote),
        content: Text(l10n.deleteNoteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l10n.delete,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      );
    },
  );
}

/// Shows a "Note deleted" snackbar with an Undo action.
///
/// Does nothing when no delete can be undone, so the action can never be a
/// no-op.
void showUndoDeleteSnackBar(BuildContext context, NotesController controller) {
  if (controller.lastRemovedNote == null) return;
  final l10n = AppLocalizations.of(context);
  const FeedbackService().undo(
    context,
    message: l10n.noteDeleted,
    actionLabel: l10n.undo,
    onUndo: () async {
      await controller.mutations.undoRemove();
      return true;
    },
  );
}

/// Shows a "Folder deleted" snackbar with an Undo action.
void showUndoDeleteFolderSnackBar(
  BuildContext context,
  NotesController controller,
) {
  final l10n = AppLocalizations.of(context);
  const FeedbackService().undo(
    context,
    message: l10n.folderDeleted,
    actionLabel: l10n.undo,
    onUndo: () async {
      await controller.mutations.folderWrites.undoDeleteFolder();
      return true;
    },
  );
}
