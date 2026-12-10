import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/folder_appearance.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/theme/app_theme.dart';
import 'package:fox/widgets/folder_icon.dart';

/// WCAG 2 relative luminance of a colour.
double _luminance(Color color) {
  double channel(double value) => value <= 0.03928
      ? value / 12.92
      : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('folder appearance', () {
    late AppLocalizations l10n;

    setUpAll(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    test('icon names resolve, unknown and null return null', () {
      expect(folderIconData('work'), isNotNull);
      expect(folderIconData('not-a-real-icon'), isNull);
      expect(folderIconData(null), isNull);
    });

    test('every icon option has a unique name and icon', () {
      expect(folderIconOptions.keys.toSet().length, folderIconOptions.length);
      expect(folderIconOptions.values.toSet().length, folderIconOptions.length);
    });

    test('every colour option has a localized name, never the raw hex', () {
      for (final hex in folderColorOptions) {
        final label = folderColorLabel(l10n, hex);
        expect(label, isNotEmpty, reason: hex);
        expect(label, isNot(hex), reason: hex);
        expect(label, isNot(l10n.noColour), reason: hex);
      }
      expect(folderColorLabel(l10n, '#123456'), l10n.noColour);
    });

    test('every icon option has a localized name, never the storage key', () {
      for (final name in folderIconOptions.keys) {
        final label = folderIconLabel(l10n, name);
        expect(label, isNotEmpty, reason: name);
        expect(label, isNot(name), reason: name);
      }
      expect(folderIconLabel(l10n, 'not-a-real-icon'), l10n.noIcon);
    });

    test('palette colours keep 3:1 against the light and dark surfaces', () {
      final accent = accentColorOptions.first;
      final surfaces = {
        'light': AppTheme.light(accent).scaffoldBackgroundColor,
        'dark': AppTheme.dark(accent).scaffoldBackgroundColor,
      };

      for (final hex in folderColorOptions) {
        final color = parseHexColor(hex);
        expect(color, isNotNull, reason: '$hex should parse');
        for (final entry in surfaces.entries) {
          final ratio = _contrast(color!, entry.value);
          expect(
            ratio,
            greaterThanOrEqualTo(3),
            reason: '$hex on the ${entry.key} surface is '
                '${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
    });
  });

  group('FolderIcon', () {
    Widget subject(Folder folder,
        {Color? fallbackColor, IconData? fallbackIcon}) {
      return MaterialApp(
        home: Scaffold(
          body: fallbackIcon == null
              ? FolderIcon(folder, fallbackColor: fallbackColor)
              : FolderIcon(
                  folder,
                  fallbackIcon: fallbackIcon,
                  fallbackColor: fallbackColor,
                ),
        ),
      );
    }

    testWidgets('an undecorated folder renders the caller fallbacks',
        (tester) async {
      await tester.pumpWidget(
        subject(
          Folder(id: 'plain', name: 'Plain', createdAt: DateTime(2025)),
          fallbackIcon: Icons.folder_outlined,
          fallbackColor: const Color(0xFF123456),
        ),
      );

      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.icon, Icons.folder_outlined);
      expect(icon.color, const Color(0xFF123456));
    });

    testWidgets('a decorated folder renders its own icon and colour',
        (tester) async {
      await tester.pumpWidget(
        subject(
          Folder(
            id: 'decorated',
            name: 'Decorated',
            createdAt: DateTime(2025),
            icon: 'star',
            color: '#388E3C',
          ),
          fallbackIcon: Icons.folder_outlined,
          fallbackColor: const Color(0xFF123456),
        ),
      );

      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.icon, Icons.star_outline);
      expect(icon.color, parseHexColor('#388E3C'));
    });
  });
}
