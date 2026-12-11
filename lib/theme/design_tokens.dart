/// Spacing, type, corner and elevation tokens shared by the app's screens.
///
/// Spacing is a 4 px grid: use the smallest step that separates two things and
/// never a raw number, so a spacing change is one edit here.
abstract final class DesignTokens {
  // Spacing, in logical pixels, on a 4 px grid.
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double spaceXxl = 32;

  // Type scale, in logical pixels, from largest to smallest.
  static const double displaySize = 28;
  static const double titleSize = 20;
  static const double bodySize = 16;
  static const double captionSize = 12;

  // Corner radii, from the tightest chip to the largest card.
  static const double radiusSm = 6;
  static const double radiusMd = 12;
  static const double radiusLg = 16;

  // Elevation. Flat surfaces are the default; raised is a dragged or floating
  // surface that has to read as above the page.
  static const double elevationFlat = 0;
  static const double elevationRaised = 4;

  /// Vertical row padding for a comfortable note list row.
  static const double rowPaddingComfortable = spaceLg;

  /// Vertical row padding for a compact note list row.
  static const double rowPaddingCompact = spaceSm;
}
