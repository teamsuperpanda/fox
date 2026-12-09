import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

/// Predefined app-wide accent colours.  The first entry is the app default.
const List<Color> accentColorOptions = [
  Color(0xFF8B9A6B), // Sage green (default)
  Color(0xFF5B8DBE), // Steel blue
  Color(0xFFD4845A), // Terracotta
  Color(0xFF9B6B9E), // Plum
  Color(0xFFCB4B4B), // Crimson
  Color(0xFF4A9B8E), // Teal
  Color(0xFFD4A843), // Amber gold
  Color(0xFF6B7B8D), // Slate
  Color(0xFFE07BA0), // Rose
  Color(0xFF5C6BC0), // Indigo
];

/// Predefined note colour palette (per-note highlight colours for the editor).
/// Empty string represents the default (no colour) option.
const List<String> noteColorOptions = [
  '', // No colour (default)
  '#FF5252', // Red
  '#FF7043', // Deep Orange
  '#FFCA28', // Amber
  '#66BB6A', // Green
  '#42A5F5', // Blue
  '#AB47BC', // Purple
  '#8D6E63', // Brown
  '#78909C', // Blue Grey
];

/// Parses a hex colour string (e.g. `'#FF5252'`) into a [Color].
///
/// Returns `null` if [hex] is null, malformed, or not exactly 7 characters.
Color? parseHexColor(String? hex) {
  if (hex == null || hex.length != 7 || !hex.startsWith('#')) return null;
  try {
    return Color(int.parse('FF${hex.substring(1)}', radix: 16));
  } catch (_) {
    return null;
  }
}

/// Localized name of a [noteColorOptions] entry, used as its screen reader
/// label. Anything outside the palette, including the empty default, reads as
/// "no colour".
String noteColorLabel(AppLocalizations l10n, String hex) {
  return switch (hex) {
    '#FF5252' => l10n.noteColourRed,
    '#FF7043' => l10n.noteColourDeepOrange,
    '#FFCA28' => l10n.noteColourAmber,
    '#66BB6A' => l10n.noteColourGreen,
    '#42A5F5' => l10n.noteColourBlue,
    '#AB47BC' => l10n.noteColourPurple,
    '#8D6E63' => l10n.noteColourBrown,
    '#78909C' => l10n.noteColourBlueGrey,
    _ => l10n.noColour,
  };
}

/// Serializes a [Color] to a `'#RRGGBB'` hex string (inverse of
/// [parseHexColor]).
String colorToHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

/// WCAG AA contrast ratio between two opaque colours.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

/// Editor background for a note colour. The tint is reduced until body text
/// ([onSurface]) keeps at least 4.5:1 contrast against the background.
Color noteEditorBackground({
  required Color noteColor,
  required Color surface,
  required Color onSurface,
}) {
  const alphas = [0.18, 0.14, 0.10, 0.06, 0.0];
  for (final alpha in alphas) {
    final blended =
        Color.alphaBlend(noteColor.withValues(alpha: alpha), surface);
    if (contrastRatio(onSurface, blended) >= 4.5) return blended;
  }
  return surface;
}
