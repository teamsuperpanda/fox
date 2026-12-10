import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

/// Centered save button, with a delete and an archive button when editing an
/// existing note.
///
/// [heroTagPrefix] separates the FAB hero tags, so two bars in one route do not
/// throw "multiple heroes share the same tag".
class NoteActionBar extends StatelessWidget {
  const NoteActionBar({
    required this.showDelete,
    required this.saving,
    required this.onDelete,
    required this.onSave,
    this.showArchive = false,
    this.archived = false,
    this.onArchive,
    this.heroTagPrefix = 'note',
    super.key,
  });

  final bool showDelete;
  final bool saving;
  final VoidCallback onDelete;
  final VoidCallback onSave;
  final bool showArchive;
  final bool archived;
  final VoidCallback? onArchive;
  final String heroTagPrefix;

  @override
  Widget build(BuildContext context) {
    final spread = showDelete || showArchive;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment:
            spread ? MainAxisAlignment.spaceBetween : MainAxisAlignment.end,
        children: [
          if (showDelete) _deleteButton(context),
          if (showArchive) _archiveButton(context),
          _saveButton(context),
        ],
      ),
    );
  }

  Widget _archiveButton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FloatingActionButton(
      heroTag: '$heroTagPrefix-archive',
      tooltip: archived ? l10n.unarchive : l10n.archive,
      onPressed: onArchive,
      child: Icon(
        archived ? Icons.unarchive_outlined : Icons.archive_outlined,
      ),
    );
  }

  Widget _deleteButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return FloatingActionButton(
      heroTag: '$heroTagPrefix-delete',
      tooltip: AppLocalizations.of(context).delete,
      backgroundColor: colorScheme.error,
      onPressed: onDelete,
      child: Icon(Icons.delete, color: colorScheme.onError),
    );
  }

  Widget _saveButton(BuildContext context) {
    return FloatingActionButton(
      heroTag: '$heroTagPrefix-save',
      tooltip: AppLocalizations.of(context).saveNote,
      onPressed: saving ? null : onSave,
      child: saving ? const _SaveProgress() : const Icon(Icons.save),
    );
  }
}

class _SaveProgress extends StatelessWidget {
  const _SaveProgress();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: Theme.of(context).colorScheme.onPrimary,
      ),
    );
  }
}
