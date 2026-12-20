import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/theme/design_tokens.dart';
import 'package:fox/widgets/settings/settings_common.dart';
import 'package:provider/provider.dart';

/// Minimum square hit area for one accent colour swatch.
const double _swatchExtent = 48;

/// Cap per row so a wide screen still reads as a compact swatch grid.
const int _maxSwatchesPerRow = 5;

/// Accent colour picker moved out of the old view options sheet.
class AppearanceSettingsSection extends StatelessWidget {
  const AppearanceSettingsSection({
    required this.accentColorOptions,
    super.key,
  });

  final List<Color> accentColorOptions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsSection(
      title: l10n.accentColor,
      children: [
        Consumer<ThemeProvider>(
          builder: (context, themeProvider, child) =>
              _buildAccentColorPicker(context, themeProvider),
        ),
      ],
    );
  }

  Widget _buildAccentColorPicker(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    final currentColor = themeProvider.accentColor;
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.spaceLg,
        vertical: DesignTokens.spaceMd,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Pack as many 48 dp touch targets per row as the card allows, up to
          // five, so the ten swatches form a compact 5x2 grid on a phone. The
          // grid stays centred instead of stretching cells on wide screens.
          final columns = ((constraints.maxWidth + 8) / (_swatchExtent + 8))
              .floor()
              .clamp(1, _maxSwatchesPerRow);
          final gridWidth = columns * _swatchExtent + (columns - 1) * 8;
          return Center(
            child: SizedBox(
              width: gridWidth,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: accentColorOptions.map((color) {
                  final isSelected =
                      color.toARGB32() == currentColor.toARGB32();
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: _accentColorLabel(l10n, color),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => themeProvider.setAccentColor(color),
                      child: SizedBox(
                        width: _swatchExtent,
                        height: _swatchExtent,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: isSelected ? 42 : 36,
                            height: isSelected ? 42 : 36,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: color.withValues(alpha: 0.4),
                                        blurRadius: 8,
                                        spreadRadius: 2,
                                      ),
                                    ]
                                  : null,
                              border: isSelected
                                  ? Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: isSelected
                                ? Icon(
                                    Icons.check,
                                    size: 20,
                                    color: ThemeData.estimateBrightnessForColor(
                                              color,
                                            ) ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Colors.black,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        },
      ),
    );
  }

  String _accentColorLabel(AppLocalizations l10n, Color color) {
    switch (color.toARGB32()) {
      case 0xFF8B9A6B:
        return l10n.accentColourSageGreen;
      case 0xFF5B8DBE:
        return l10n.accentColourSteelBlue;
      case 0xFFD4845A:
        return l10n.accentColourTerracotta;
      case 0xFF9B6B9E:
        return l10n.accentColourPlum;
      case 0xFFCB4B4B:
        return l10n.accentColourCrimson;
      case 0xFF4A9B8E:
        return l10n.accentColourTeal;
      case 0xFFD4A843:
        return l10n.accentColourAmberGold;
      case 0xFF6B7B8D:
        return l10n.accentColourSlate;
      case 0xFFE07BA0:
        return l10n.accentColourRose;
      case 0xFF5C6BC0:
        return l10n.accentColourIndigo;
      default:
        return l10n.accentColor;
    }
  }
}
