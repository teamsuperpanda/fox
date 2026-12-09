import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/models/note_colors.dart';

/// Editor background for the note's colour: the scaffold surface unless the
/// note has a colour, reduced until body text keeps its contrast.
Color noteEditorTint(BuildContext context, String? hex) {
  final noteColor = parseHexColor(hex);
  final theme = Theme.of(context);
  final surface = theme.scaffoldBackgroundColor;
  if (noteColor == null) return surface;
  return noteEditorBackground(
    noteColor: noteColor,
    surface: surface,
    onSurface: theme.colorScheme.onSurface,
  );
}

/// Code blocks get a monospace style that reads in both themes, and links use
/// the theme accent so they read as links in both themes. Only these styles are
/// returned here: Quill's editor merges them over its own defaults, so
/// paragraph and heading styles stay untouched.
DefaultStyles noteEditorStyles(BuildContext context) {
  final colorScheme = Theme.of(context).colorScheme;
  return DefaultStyles(
    link: TextStyle(
      color: colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: colorScheme.primary,
    ),
    code: DefaultTextBlockStyle(
      TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Courier New', 'Courier'],
        fontSize: 14,
        height: 1.4,
        color: colorScheme.onSurface,
      ),
      const HorizontalSpacing(8, 8),
      const VerticalSpacing(4, 4),
      VerticalSpacing.zero,
      BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
}
