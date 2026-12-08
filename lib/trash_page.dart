import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:intl/intl.dart';

/// Lists trashed notes with restore and permanent delete actions.
class TrashPage extends StatelessWidget {
  const TrashPage({required this.controller, super.key});

  final NotesController controller;

  static final DateFormat _dateFormat = DateFormat.yMMMd().add_jm();

  Future<void> _confirmEmpty(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.emptyTrash),
        content: Text(l10n.emptyTrashConfirm),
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
    if (confirmed ?? false) {
      await controller.emptyTrash();
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Note note,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteForever),
        content: Text(l10n.deleteForeverConfirm),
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
    if (confirmed ?? false) {
      await controller.deletePermanently(note.id);
    }
  }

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
                  : () => _confirmEmpty(context),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) =>
            _TrashBody(controller: controller, onDelete: _confirmDelete),
      ),
    );
  }
}

/// The trash list, or the empty-state message.
class _TrashBody extends StatelessWidget {
  const _TrashBody({required this.controller, required this.onDelete});

  final NotesController controller;
  final Future<void> Function(BuildContext context, Note note) onDelete;

  @override
  Widget build(BuildContext context) {
    final trashed = controller.trash;
    if (trashed.isEmpty) {
      return const _TrashEmpty();
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            AppLocalizations.of(context).trashRetentionInfo,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: trashed.length,
            itemBuilder: (context, index) {
              final note = trashed[index];
              return _TrashTile(
                note: note,
                onRestore: () => controller.restore(note.id),
                onDelete: () => onDelete(context, note),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Shown when the trash holds no notes.
class _TrashEmpty extends StatelessWidget {
  const _TrashEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          AppLocalizations.of(context).trashEmpty,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}

/// One trashed note, with restore and permanent-delete actions.
class _TrashTile extends StatelessWidget {
  const _TrashTile({
    required this.note,
    required this.onRestore,
    required this.onDelete,
  });

  final Note note;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deletedAt = note.deletedAt;
    return ListTile(
      title: Text(note.title.isEmpty ? l10n.untitled : note.title),
      subtitle: deletedAt == null
          ? null
          : Text(TrashPage._dateFormat.format(deletedAt)),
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
