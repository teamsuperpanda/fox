import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note_colors.dart';

/// App bar for the note editor: back, saved indicator, folder, tags, colour,
/// toolbar and pin.
class NoteEditorAppBar extends StatelessWidget implements PreferredSizeWidget {
  const NoteEditorAppBar({
    required this.pinned,
    required this.color,
    required this.folderId,
    required this.showToolbar,
    required this.saved,
    required this.onFolder,
    required this.onTags,
    required this.onColor,
    required this.onToggleToolbar,
    required this.onTogglePin,
    this.onBack,
    this.onArchive,
    super.key,
  });

  final bool pinned;
  final String? color;
  final String? folderId;
  final bool showToolbar;
  final bool saved;
  final VoidCallback? onBack;
  final VoidCallback onFolder;
  final VoidCallback onTags;
  final VoidCallback onColor;
  final VoidCallback onToggleToolbar;
  final VoidCallback onTogglePin;
  final VoidCallback? onArchive;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: onBack,
        tooltip: l10n.back,
      ),
      actions: [
        if (saved) _SavedIndicator(tooltip: l10n.saved),
        _folderAction(l10n),
        _tagsAction(l10n),
        _colourAction(l10n),
        _toolbarAction(l10n),
        _pinAction(l10n),
        if (onArchive != null) _archiveAction(l10n),
      ],
    );
  }

  Widget _folderAction(AppLocalizations l10n) => IconButton(
        tooltip: l10n.folder,
        icon: Icon(folderId != null ? Icons.folder : Icons.folder_outlined),
        onPressed: onFolder,
      );

  Widget _tagsAction(AppLocalizations l10n) => IconButton(
        tooltip: l10n.tags,
        icon: const Icon(Icons.label_outline),
        onPressed: onTags,
      );

  Widget _colourAction(AppLocalizations l10n) => IconButton(
        tooltip: l10n.noteColour,
        icon: color != null
            ? Icon(Icons.circle, color: parseHexColor(color))
            : const Icon(Icons.palette_outlined),
        onPressed: onColor,
      );

  Widget _toolbarAction(AppLocalizations l10n) => IconButton(
        tooltip: showToolbar
            ? l10n.hideFormattingToolbar
            : l10n.showFormattingToolbar,
        icon: Icon(
          showToolbar ? Icons.text_format : Icons.text_format_outlined,
        ),
        onPressed: onToggleToolbar,
      );

  Widget _pinAction(AppLocalizations l10n) => IconButton(
        tooltip: pinned ? l10n.unpin : l10n.pin,
        icon: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
        onPressed: onTogglePin,
      );

  Widget _archiveAction(AppLocalizations l10n) => IconButton(
        tooltip: l10n.archive,
        icon: const Icon(Icons.archive_outlined),
        onPressed: onArchive,
      );
}

class _SavedIndicator extends StatelessWidget {
  const _SavedIndicator({required this.tooltip});

  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Tooltip(
        message: tooltip,
        child: const Icon(Icons.check_circle_outline, size: 20),
      ),
    );
  }
}
