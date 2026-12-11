import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/theme/app_theme.dart';
import 'package:fox/theme/design_tokens.dart';

void main() {
  group('DesignTokens', () {
    test('spacing follows the 4/8 px scale in ascending steps', () {
      expect(
        [
          DesignTokens.spaceXs,
          DesignTokens.spaceSm,
          DesignTokens.spaceMd,
          DesignTokens.spaceLg,
          DesignTokens.spaceXl,
          DesignTokens.spaceXxl,
        ],
        [4, 8, 12, 16, 24, 32],
      );
    });

    test('the type scale descends from display to caption', () {
      expect(DesignTokens.displaySize, greaterThan(DesignTokens.titleSize));
      expect(DesignTokens.titleSize, greaterThan(DesignTokens.bodySize));
      expect(DesignTokens.bodySize, greaterThan(DesignTokens.captionSize));
      expect(DesignTokens.captionSize, 12);
    });

    test('radii and elevation grow from the tightest to the largest', () {
      expect(DesignTokens.radiusSm, lessThan(DesignTokens.radiusMd));
      expect(DesignTokens.radiusMd, lessThan(DesignTokens.radiusLg));
      expect(DesignTokens.elevationFlat, 0);
      expect(
        DesignTokens.elevationRaised,
        greaterThan(DesignTokens.elevationFlat),
      );
    });

    test('a compact row is shorter than a comfortable one', () {
      expect(
        DesignTokens.rowPaddingCompact,
        lessThan(DesignTokens.rowPaddingComfortable),
      );
      expect(
        DesignTokens.rowPaddingComfortable,
        DesignTokens.spaceLg,
      );
    });

    test('the theme builds with the token title size', () {
      final theme = AppTheme.light(Colors.green);
      expect(
        theme.appBarTheme.titleTextStyle?.fontSize,
        DesignTokens.titleSize,
      );
    });
  });
}
