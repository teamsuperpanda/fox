import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/note_export.dart';

/// Picks the format a note is shared as. Pops the chosen [NoteExportFormat],
/// or null when dismissed.
class NoteShareFormatDialog extends StatelessWidget {
  const NoteShareFormatDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SimpleDialog(
      title: Text(l10n.shareNote),
      children: [
        for (final (format, label) in [
          (NoteExportFormat.markdown, l10n.shareAsMarkdown),
          (NoteExportFormat.plainText, l10n.shareAsPlainText),
          (NoteExportFormat.html, l10n.shareAsHtml),
        ])
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(format),
            child: Text(label),
          ),
      ],
    );
  }
}
