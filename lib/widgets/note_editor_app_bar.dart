import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/widgets/home_actions_menu.dart';

/// App bar for the note editor: back, folder, tags, colour, toolbar, pin and
/// share.
///
/// A phone-width bar cannot fit every action as a row, so below
/// [_actionsBreakWidth] the metadata and formatting actions move into one
/// overflow menu, matching the home page.
class NoteEditorAppBar extends StatelessWidget implements PreferredSizeWidget {
  const NoteEditorAppBar({
    required this.pinned,
    required this.color,
    required this.folderId,
    required this.showToolbar,
    required this.onFolder,
    required this.onTags,
    required this.onColor,
    required this.onToggleToolbar,
    required this.onTogglePin,
    required this.onShare,
    this.onBack,
    super.key,
  });

  final bool pinned;
  final String? color;
  final String? folderId;
  final bool showToolbar;
  final VoidCallback? onBack;
  final VoidCallback onFolder;
  final VoidCallback onTags;
  final VoidCallback onColor;
  final VoidCallback onToggleToolbar;
  final VoidCallback onTogglePin;
  final VoidCallback onShare;

  /// Leading back button plus the six 48 dp actions need 344 dp; below that
  /// the metadata and formatting actions fold into the overflow menu.
  static const double _actionsBreakWidth = 344;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = AppLocalizations.of(context);
        final narrow = constraints.maxWidth <= _actionsBreakWidth;
        return AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: onBack,
            tooltip: l10n.back,
          ),
          actions: narrow ? _narrowActions(l10n) : _wideActions(l10n),
        );
      },
    );
  }

  List<Widget> _narrowActions(AppLocalizations l10n) => [
        _pinAction(l10n),
        HomeActionsMenu(
          tooltip: l10n.moreActions,
          actions: () => _overflowActions(l10n),
        ),
      ];

  List<HomeAction> _overflowActions(AppLocalizations l10n) => [
        HomeAction(
          icon: folderId != null ? Icons.folder : Icons.folder_outlined,
          label: l10n.folder,
          onSelected: onFolder,
        ),
        HomeAction(
          icon: Icons.label_outline,
          label: l10n.tags,
          onSelected: onTags,
        ),
        HomeAction(
          icon: color != null ? Icons.circle : Icons.palette_outlined,
          iconColor: parseHexColor(color),
          label: l10n.noteColour,
          onSelected: onColor,
        ),
        HomeAction(
          icon: showToolbar ? Icons.text_format : Icons.text_format_outlined,
          label: showToolbar
              ? l10n.hideFormattingToolbar
              : l10n.showFormattingToolbar,
          onSelected: onToggleToolbar,
        ),
        HomeAction(
          icon: Icons.share_outlined,
          label: l10n.shareNote,
          onSelected: onShare,
        ),
      ];

  List<Widget> _wideActions(AppLocalizations l10n) => [
        _folderAction(l10n),
        _tagsAction(l10n),
        _colourAction(l10n),
        _toolbarAction(l10n),
        _pinAction(l10n),
        IconButton(
          tooltip: l10n.shareNote,
          icon: const Icon(Icons.share_outlined),
          onPressed: onShare,
        ),
      ];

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
}
