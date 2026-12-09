import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note_colors.dart';

/// Per-note highlight colour picker.
///
/// Calls [onSelected] with the chosen hex value, or `null` for "no colour",
/// then closes.
class NoteColorPickerDialog extends StatelessWidget {
  const NoteColorPickerDialog({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.noteColour),
      content: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final hex in noteColorOptions)
            _ColorSwatch(
              hex: hex,
              selected: selected == hex,
              label: noteColorLabel(l10n, hex),
              onSelected: onSelected,
            ),
        ],
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.hex,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final String hex;
  final bool selected;
  final String label;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          onSelected(hex.isEmpty ? null : hex);
          Navigator.of(context).pop();
        },
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(child: _dot(context)),
        ),
      ),
    );
  }

  Widget _dot(BuildContext context) {
    final displayColor = parseHexColor(hex);
    // The tick has to read against every swatch, including amber.
    final checkColor = displayColor == null ||
            ThemeData.estimateBrightnessForColor(displayColor) ==
                Brightness.light
        ? Colors.black
        : Colors.white;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: displayColor ??
            Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 3,
        ),
      ),
      child: _swatchIcon(context, checkColor),
    );
  }

  Widget? _swatchIcon(BuildContext context, Color checkColor) {
    if (hex.isEmpty) {
      return Icon(
        Icons.block,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      );
    }
    return selected ? Icon(Icons.check, size: 20, color: checkColor) : null;
  }
}
