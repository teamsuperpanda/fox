import 'package:flutter/material.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/folder_appearance.dart';
import 'package:fox/models/note_colors.dart';

/// The folder's chosen icon, tinted with its colour when one is set.
///
/// [fallbackIcon] and [fallbackColor] keep a folder with no appearance looking
/// exactly as it did before folders could be decorated.
class FolderIcon extends StatelessWidget {
  const FolderIcon(
    this.folder, {
    super.key,
    this.size = 24,
    this.fallbackIcon = Icons.folder,
    this.fallbackColor,
  });

  final Folder folder;
  final double size;
  final IconData fallbackIcon;
  final Color? fallbackColor;

  @override
  Widget build(BuildContext context) {
    return Icon(
      folderIconData(folder.icon) ?? fallbackIcon,
      size: size,
      color: parseHexColor(folder.color) ?? fallbackColor,
    );
  }
}
