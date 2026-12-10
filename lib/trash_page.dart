import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:intl/intl.dart';

class TrashPage extends StatelessWidget {
  const TrashPage({required this.controller, super.key});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.trash),
        actions: [
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) => IconButton(
              tooltip: l10n.emptyTrash,
              icon: const Icon(Icons.delete_sweep),
              onPressed: controller.trash.isEmpty
                  ? null
                  : () => _confirmEmpty(context, controller),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => _TrashBody(
          controller: controller,
          onRestore: (note) => _restore(context, controller, note),
          onDelete: (note) => _confirmDelete(context, controller, note),
        ),
      ),
    );
  }
}

/// Hides a delete snackbar whose target a trash action removed.
void _dismissUndoSnackBar(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
}

Future<void> _restore(
  BuildContext context,
  NotesController controller,
  Note note,
) async {
  final l10n = AppLocalizations.of(context);
  await _run(
    context,
    () => controller.mutations.restore(note.id),
    l10n.errorRestoringNote,
  );
}

Future<void> _confirmEmpty(
  BuildContext context,
  NotesController controller,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed =
      await _confirm(context, l10n.emptyTrash, l10n.emptyTrashConfirm);
  if (!confirmed || !context.mounted) return;
  await _run(context, controller.emptyTrash, l10n.errorEmptyingTrash);
}

Future<void> _confirmDelete(
  BuildContext context,
  NotesController controller,
  Note note,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed =
      await _confirm(context, l10n.deleteForever, l10n.deleteForeverConfirm);
  if (!confirmed || !context.mounted) return;
  await _run(
    context,
    () => controller.mutations.deleteNow(note.id),
    l10n.errorDeletingForever,
  );
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            l10n.delete,
            style: TextStyle(color: Theme.of(ctx).colorScheme.error),
          ),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Runs a trash write, hides the stale snackbar and reports failures.
Future<void> _run(
  BuildContext context,
  Future<void> Function() write,
  String Function(String error) errorMessage,
) async {
  try {
    await write();
    if (context.mounted) _dismissUndoSnackBar(context);
  } catch (e) {
    if (!context.mounted) return;
    const FeedbackService().error(context, errorMessage(e.toString()));
  }
}

class _TrashBody extends StatelessWidget {
  const _TrashBody({
    required this.controller,
    required this.onRestore,
    required this.onDelete,
  });

  final NotesController controller;
  final ValueChanged<Note> onRestore;
  final ValueChanged<Note> onDelete;

  @override
  Widget build(BuildContext context) {
    final trashed = controller.trash;
    if (trashed.isEmpty) return _empty(context);
    return Column(
      children: [
        _retention(context),
        Expanded(
          child: ListView.builder(
            itemCount: trashed.length,
            itemBuilder: (context, index) => _tile(trashed[index]),
          ),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.delete_outline,
              size: 64,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.trashEmpty,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(l10n.back),
            ),
          ],
        ),
      ),
    );
  }

  Widget _retention(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          AppLocalizations.of(context).trashRetentionInfo,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );

  Widget _tile(Note note) => _TrashTile(
        note: note,
        onRestore: () => onRestore(note),
        onDelete: () => onDelete(note),
      );
}

class _TrashTile extends StatelessWidget {
  const _TrashTile({
    required this.note,
    required this.onRestore,
    required this.onDelete,
  });

  final Note note;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  /// Formats in the app locale; the ambient default is not set.
  static String _formatDate(BuildContext context, DateTime deletedAt) {
    final format =
        DateFormat.yMMMd(Localizations.localeOf(context).toString()).add_jm();
    return format.format(deletedAt);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deletedAt = note.deletedAt;
    return ListTile(
      title: Text(note.title.isEmpty ? l10n.untitled : note.title),
      subtitle:
          deletedAt == null ? null : Text(_formatDate(context, deletedAt)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.restore,
            icon: const Icon(Icons.restore_from_trash),
            onPressed: onRestore,
          ),
          IconButton(
            tooltip: l10n.deleteForever,
            icon: const Icon(Icons.delete_forever),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
