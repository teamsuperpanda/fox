import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/widgets/folder_icon.dart';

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

  /// Label shown for a folder. Defaults to the folder's path through
  /// [folders], so two nested folders named the same stay distinguishable.
  final String Function(Folder folder)? folderLabel;

  String _labelFor(Folder folder) {
    final custom = folderLabel;
    if (custom != null) return custom(folder);

    final names = [folder.name];
    var parentId = folder.parentId;
    // A cycle in stored parents must not spin here.
    for (var depth = 0; parentId != null && depth < folders.length; depth++) {
      final parent = _folderById(parentId);
      if (parent == null) break;
      names.insert(0, parent.name);
      parentId = parent.parentId;
    }
    return names.join(' / ');
  }

  Folder? _folderById(String id) {
    for (final folder in folders) {
      if (folder.id == id) return folder;
    }
    return null;
  }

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
              leading: Icon(
                Icons.notes,
                color: selectedFolderId == null
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              label: l10n.noFolder,
              selected: selectedFolderId == null,
              onTap: () {
                onSelected(null);
                Navigator.of(context).pop();
              },
            ),
            for (final folder in folders)
              _FolderTile(
                leading: FolderIcon(folder),
                label: _labelFor(folder),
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
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: leading,
      title: Text(label),
      selected: selected,
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      onTap: onTap,
    );
  }
}
