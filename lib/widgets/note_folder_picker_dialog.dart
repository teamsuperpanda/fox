import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder.dart';

/// Folder picker for a note.
///
/// Calls [onSelected] with the chosen folder id, or `null` for "No Folder",
/// then closes.
class NoteFolderPickerDialog extends StatelessWidget {
  const NoteFolderPickerDialog({
    required this.folders,
    required this.selectedFolderId,
    required this.onSelected,
    this.folderLabel,
    super.key,
  });

  final List<Folder> folders;
  final String? selectedFolderId;
  final ValueChanged<String?> onSelected;

  /// Label shown for a folder, so nested folders can show their full path.
  final String Function(Folder folder)? folderLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.moveToFolder),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FolderTile(
              icon: Icons.notes,
              label: l10n.noFolder,
              selected: selectedFolderId == null,
              onTap: () {
                onSelected(null);
                Navigator.of(context).pop();
              },
            ),
            for (final folder in folders)
              _FolderTile(
                icon: Icons.folder,
                label: folderLabel?.call(folder) ?? folder.name,
                selected: selectedFolderId == folder.id,
                onTap: () {
                  onSelected(folder.id);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(label),
      selected: selected,
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      onTap: onTap,
    );
  }
}
