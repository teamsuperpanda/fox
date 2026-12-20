import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';

/// Picks one existing note for a shared capture to append to.
///
/// Pops the chosen [Note], or null when dismissed.
class NotePickerDialog extends StatelessWidget {
  const NotePickerDialog({required this.notes, super.key});

  final List<Note> notes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.addToExistingNote),
      content: SizedBox(
        width: double.maxFinite,
        child: notes.isEmpty
            ? Text(l10n.noNotesYet)
            : ListView.builder(
                shrinkWrap: true,
                itemCount: notes.length,
                itemBuilder: (context, index) {
                  final note = notes[index];
                  final title = note.title.trim().isEmpty
                      ? l10n.untitled
                      : note.title.trim();
                  return ListTile(
                    title: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(context).pop(note),
                  );
                },
              ),
      ),
    );
  }
}
