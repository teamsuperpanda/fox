import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/folder_appearance.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/folder_icon.dart';
import 'package:fox/widgets/input_counter.dart';

/// A dialog that lets the user manage folders: create, rename, delete, edit
/// the icon and colour, and select a folder filter.
class FoldersDialog extends StatefulWidget {
  const FoldersDialog({required this.controller, super.key});
  final NotesController controller;

  @override
  State<FoldersDialog> createState() => _FoldersDialogState();
}

class _FoldersDialogState extends State<FoldersDialog> {
  final _folderNameCtrl = TextEditingController();

  NotesController get controller => widget.controller;

  @override
  void dispose() {
    _folderNameCtrl.dispose();
    super.dispose();
  }

  /// Rebuilds the open dialog after a write. Every caller awaits a write first,
  /// so the dialog may already be gone by the time it returns.
  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _addFolder() async {
    final name = _folderNameCtrl.text.trim();
    if (name.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    if (name.characters.length > AppConstants.maxFolderNameLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tooLong(AppConstants.maxFolderNameLength))),
      );
      return;
    }
    if (controller.folderNameExists(name)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.folderAlreadyExists)),
      );
      return;
    }
    await controller.mutations.folderWrites.addFolder(name);
    if (!mounted) return;
    _folderNameCtrl.clear();
    _refresh();
  }

  Future<void> _renameFolder(String id, String currentName) async {
    final l10n = AppLocalizations.of(context);
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameFolderDialog(initialName: currentName),
    );
    if (!mounted) return;
    if (newName != null && newName.trim().isNotEmpty) {
      if (newName.trim().characters.length > AppConstants.maxFolderNameLength) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.tooLong(AppConstants.maxFolderNameLength)),
          ),
        );
        return;
      }
      if (controller.folderNameExists(newName, exceptId: id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.folderAlreadyExists)),
        );
        return;
      }
      await controller.mutations.folderWrites.renameFolder(id, newName);
      _refresh();
    }
  }

  Future<void> _editAppearance(Folder folder) async {
    final result = await showDialog<_FolderAppearance>(
      context: context,
      builder: (_) => _FolderAppearanceDialog(folder: folder),
    );
    if (!mounted || result == null) return;
    await controller.setFolderAppearance(
      folder.id,
      icon: result.icon,
      color: result.color,
      clearIcon: result.icon == null,
      clearColor: result.color == null,
    );
    _refresh();
  }

  Future<void> _addSubfolder(Folder parent) async {
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameFolderDialog(
        initialName: '',
        title: l10n.subfolder,
        confirmLabel: l10n.create,
      ),
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    if (name.trim().characters.length > AppConstants.maxFolderNameLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tooLong(AppConstants.maxFolderNameLength))),
      );
      return;
    }
    // Match the top-level path: a duplicate name is rejected, not merged.
    if (controller.folderNameExists(name)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.folderAlreadyExists)),
      );
      return;
    }
    await controller.mutations.folderWrites
        .addFolder(name, parentId: parent.id);
    _refresh();
  }

  /// Selects [id] as the folder filter. The controller rolls a failed settings
  /// write back and rethrows, so it is caught here instead of escaping from an
  /// `unawaited` handler as an uncaught async error.
  Future<void> _selectFolder(String? id) async {
    try {
      await controller.setSelectedFolder(id);
    } catch (e) {
      debugPrint('FoldersDialog: failed to persist the folder filter: $e');
    }
    _refresh();
  }

  Future<void> _deleteFolder(String id) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteFolder),
        content: Text(l10n.deleteFolderMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.delete,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed ?? false) {
      try {
        await controller.mutations.folderWrites.deleteFolder(id);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.errorDeletingFolder(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        return;
      }
      if (!mounted) return;
      showUndoDeleteFolderSnackBar(context, controller);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.folders),
      content: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _folderNameCtrl,
                decoration: InputDecoration(
                  hintText: l10n.newFolderName,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: l10n.addFolder,
                    onPressed: _addFolder,
                  ),
                ),
                onSubmitted: (_) => _addFolder(),
                maxLength: AppConstants.maxFolderNameLength,
                maxLengthEnforcement: MaxLengthEnforcement.none,
                buildCounter: inputCounter,
              ),
              const SizedBox(height: 16),
              // "All Notes" option. The ListTile already speaks its title.
              ListTile(
                leading: Icon(
                  Icons.folder_open,
                  color: controller.selectedFolderId == null
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                title: Text(l10n.allNotes),
                selected: controller.selectedFolderId == null,
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                onTap: () {
                  unawaited(_selectFolder(null));
                },
              ),
              // "Unfiled" option
              ListTile(
                leading: Icon(
                  Icons.notes,
                  color: controller.selectedFolderId ==
                          AppConstants.unfiledFolderId
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                title: Text(l10n.unfiled),
                selected:
                    controller.selectedFolderId == AppConstants.unfiledFolderId,
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                onTap: () {
                  unawaited(_selectFolder(AppConstants.unfiledFolderId));
                },
              ),
              // Nested folders, roots then their children.
              ..._folderTiles(context),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
    );
  }

  List<Widget> _folderTiles(BuildContext context) {
    final tiles = <Widget>[];
    for (final root in controller.rootFolders) {
      tiles.add(_folderTile(context, root, depth: 0));
      for (final child in controller.childFolders(root.id)) {
        tiles.add(_folderTile(context, child, depth: 1));
      }
    }
    return tiles;
  }

  Widget _folderTile(
    BuildContext context,
    Folder folder, {
    required int depth,
  }) {
    final l10n = AppLocalizations.of(context);
    final selected = controller.selectedFolderId == folder.id;
    // The ListTile already speaks its title; an extra Semantics label here made
    // screen readers announce the folder name twice.
    return Padding(
      padding: EdgeInsetsDirectional.only(start: depth * 16),
      child: ListTile(
        leading: depth == 0
            ? FolderIcon(folder)
            : Icon(
                Icons.subdirectory_arrow_right,
                color: selected ? Theme.of(context).colorScheme.primary : null,
              ),
        title: Text(
          depth == 0 ? folder.name : controller.folderPath(folder.id),
        ),
        selected: selected,
        contentPadding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        onTap: () {
          unawaited(_selectFolder(folder.id));
        },
        trailing: PopupMenuButton<String>(
          tooltip: l10n.folderActions,
          itemBuilder: (_) => [
            PopupMenuItem(value: 'appearance', child: Text(l10n.appearance)),
            PopupMenuItem(value: 'rename', child: Text(l10n.rename)),
            if (depth == 0)
              PopupMenuItem(
                value: 'subfolder',
                child: Text(l10n.subfolder),
              ),
            PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
          ],
          onSelected: (action) async {
            if (action == 'appearance') {
              await _editAppearance(folder);
            } else if (action == 'rename') {
              await _renameFolder(folder.id, folder.name);
            } else if (action == 'subfolder') {
              await _addSubfolder(folder);
            } else if (action == 'delete') {
              await _deleteFolder(folder.id);
            }
          },
        ),
      ),
    );
  }
}

class _RenameFolderDialog extends StatefulWidget {
  const _RenameFolderDialog({
    required this.initialName,
    this.title,
    this.confirmLabel,
  });

  final String initialName;
  final String? title;
  final String? confirmLabel;

  @override
  State<_RenameFolderDialog> createState() => _RenameFolderDialogState();
}

class _RenameFolderDialogState extends State<_RenameFolderDialog> {
  // Owned by the dialog so it is disposed with the route, not when the
  // caller's await returns (the dialog is still animating out then).
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title ?? l10n.renameFolder),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: l10n.folderName),
        maxLength: AppConstants.maxFolderNameLength,
        maxLengthEnforcement: MaxLengthEnforcement.none,
        buildCounter: inputCounter,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(widget.confirmLabel ?? l10n.rename),
        ),
      ],
    );
  }
}

class _FolderAppearance {
  const _FolderAppearance({this.icon, this.color});
  final String? icon;
  final String? color;
}

class _FolderAppearanceDialog extends StatefulWidget {
  const _FolderAppearanceDialog({required this.folder});
  final Folder folder;

  @override
  State<_FolderAppearanceDialog> createState() =>
      _FolderAppearanceDialogState();
}

class _FolderAppearanceDialogState extends State<_FolderAppearanceDialog> {
  late String? _icon = widget.folder.icon;
  late String? _color = widget.folder.color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.folderAppearance),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.folderIcon),
            const SizedBox(height: 8),
            _iconChoices(context),
            const SizedBox(height: 16),
            Text(l10n.folderColour),
            const SizedBox(height: 8),
            _colorChoices(context),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context)
              .pop(_FolderAppearance(icon: _icon, color: _color)),
          child: Text(l10n.save),
        ),
      ],
    );
  }

  Widget _iconChoices(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    Color? highlight(bool isSelected) =>
        isSelected ? colorScheme.primary.withValues(alpha: 0.15) : null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        IconButton(
          tooltip: l10n.noIcon,
          onPressed: () => setState(() => _icon = null),
          icon: const Icon(Icons.block),
          style:
              IconButton.styleFrom(backgroundColor: highlight(_icon == null)),
        ),
        for (final entry in folderIconOptions.entries)
          IconButton(
            tooltip: folderIconLabel(l10n, entry.key),
            onPressed: () => setState(() => _icon = entry.key),
            icon: Icon(entry.value),
            style: IconButton.styleFrom(
                backgroundColor: highlight(_icon == entry.key)),
          ),
      ],
    );
  }

  Widget _colorChoices(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        Semantics(
          label: l10n.noColour,
          child: Tooltip(
            message: l10n.noColour,
            child: GestureDetector(
              onTap: () => setState(() => _color = null),
              child: _ColorDot(
                color: colorScheme.surfaceContainerHighest,
                selected: _color == null,
                child: Icon(
                  Icons.block,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        for (final hex in folderColorOptions)
          _colorChoice(context, hex, colorScheme),
      ],
    );
  }

  Widget _colorChoice(
      BuildContext context, String hex, ColorScheme colorScheme) {
    final l10n = AppLocalizations.of(context);
    final selected = _color == hex;
    final label = folderColorLabel(l10n, hex);
    return Semantics(
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onTap: () => setState(() => _color = hex),
          child: _ColorDot(
            color: parseHexColor(hex) ?? colorScheme.primary,
            selected: selected,
            child: selected
                ? const Icon(Icons.check, size: 20, color: Colors.white)
                : null,
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    this.child,
  });

  final Color color;
  final bool selected;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 3,
        ),
      ),
      child: child,
    );
  }
}
