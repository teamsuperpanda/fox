import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

/// The editor's single bottom-right save FAB.
///
/// Editing a note can only save and close; archive and delete live on the
/// note list instead.
///
/// [heroTagPrefix] separates the FAB hero tags, so two bars in one route do not
/// throw "multiple heroes share the same tag".
class NoteActionBar extends StatelessWidget {
  const NoteActionBar({
    required this.saving,
    required this.onSave,
    this.heroTagPrefix = 'note',
    super.key,
  });

  final bool saving;
  final VoidCallback onSave;
  final String heroTagPrefix;

  @override
  Widget build(BuildContext context) {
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
