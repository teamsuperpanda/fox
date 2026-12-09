import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';

/// Lists archived notes and lets the user move them back to the main list.
class ArchivePage extends StatelessWidget {
  const ArchivePage({required this.controller, super.key});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.archive)),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => _ArchivedNotes(controller: controller),
      ),
    );
  }
}

class _ArchivedNotes extends StatelessWidget {
  const _ArchivedNotes({required this.controller});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final archived = controller.archivedNotes;
    if (archived.isEmpty) return _empty(context);
    return Column(
      children: [
        _header(context),
        Expanded(
          child: ListView.builder(
            itemCount: archived.length,
            itemBuilder: (context, index) => _ArchivedNoteTile(
              note: archived[index],
              controller: controller,
            ),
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
        child: Text(
          l10n.archiveEmpty,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        AppLocalizations.of(context).archiveInfo,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

class _ArchivedNoteTile extends StatelessWidget {
  const _ArchivedNoteTile({required this.note, required this.controller});

  final Note note;
  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      title: Text(note.title.isEmpty ? l10n.untitled : note.title),
      subtitle: Text(
        controller.getFolderName(note.folderId) ?? l10n.unfiled,
      ),
      trailing: IconButton(
        tooltip: l10n.restore,
        icon: const Icon(Icons.unarchive),
        onPressed: () async {
          final messenger = ScaffoldMessenger.maybeOf(context);
          try {
            await controller.unarchive(note.id);
          } catch (e) {
            debugPrint('Fox: unarchive write failed: $e');
            messenger?.showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
          }
        },
      ),
    );
  }
}
