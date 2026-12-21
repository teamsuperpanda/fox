import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';

/// Archived notes: restore one, or open it to edit. Archive and restore live
/// on this page; the editor only saves.
class ArchivePage extends StatelessWidget {
  const ArchivePage({required this.controller, super.key});

  final NotesController controller;

  Future<void> _showArchiveHelp(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.archivedNotes),
        content: Text(l10n.archiveHelpMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.archivedNotes),
        actions: [
          IconButton(
            tooltip: l10n.archiveHelp,
            icon: const Icon(Icons.help_outline),
            onPressed: () => _showArchiveHelp(context, l10n),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => _ArchiveBody(controller: controller),
      ),
    );
  }
}

class _ArchiveBody extends StatelessWidget {
  const _ArchiveBody({required this.controller});

  final NotesController controller;

  Future<void> _restore(BuildContext context, Note note) async {
    try {
      await controller.mutations.archiveWrites.unarchive(note.id);
    } catch (e) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      const FeedbackService().error(
        context,
        l10n.errorUnarchivingNote(e.toString()),
        retryLabel: l10n.retry,
        onRetry: () => _restore(context, note),
      );
    }
  }

  Future<void> _open(BuildContext context, Note note) async {
    await Navigator.of(context).push<NoteDetailResult>(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(existing: note, controller: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = controller.archivedNotes;
    if (notes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppLocalizations.of(context).archiveEmpty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: notes.length,
      itemBuilder: (context, index) => _archiveTile(context, notes[index]),
    );
  }

  Widget _archiveTile(BuildContext context, Note note) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      title: Text(note.title.isEmpty ? l10n.untitled : note.title),
      onTap: () => _open(context, note),
      trailing: IconButton(
        tooltip: l10n.unarchive,
        icon: const Icon(Icons.unarchive_outlined),
        onPressed: () => _restore(context, note),
      ),
    );
  }
}
