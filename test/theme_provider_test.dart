import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/settings_service.dart';

import 'test_helpers.dart';

void main() {
  group('ThemeProvider', () {
    SettingsService memorySettings() =>
        SettingsService(boxes: const ClosedBoxSource());

    ThemeProvider createProvider(
      WidgetTester tester, {
      Brightness systemBrightness = Brightness.light,
      SettingsService? settings,
    }) {
      tester.platformDispatcher.platformBrightnessTestValue = systemBrightness;
      final provider =
          ThemeProvider(settingsRepository: settings ?? memorySettings());
      addTearDown(() {
        provider.dispose();
        tester.platformDispatcher.clearPlatformBrightnessTestValue();
      });
      return provider;
    }

    testWidgets('follows system brightness at launch', (tester) async {
      final light = createProvider(tester);
      expect(light.themeMode, ThemeMode.light);
      expect(light.getThemeIcon(), Icons.wb_sunny_outlined);

      final dark = createProvider(tester, systemBrightness: Brightness.dark);
      expect(dark.themeMode, ThemeMode.dark);
      expect(dark.getThemeIcon(), Icons.nightlight_round);
    });

    testWidgets('follows system brightness live and notifies listeners',
        (tester) async {
      final provider = createProvider(tester);
      var notifications = 0;
      provider.addListener(() => notifications++);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.getThemeIcon(), Icons.nightlight_round);
      expect(notifications, 1);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;

      expect(provider.themeMode, ThemeMode.light);
      expect(provider.getThemeIcon(), Icons.wb_sunny_outlined);
      expect(notifications, 2);
    });

    testWidgets('one tap flips the effective mode and icon', (tester) async {
      final provider = createProvider(tester);
      var notifications = 0;
      provider.addListener(() => notifications++);

      provider.toggleTheme();
      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.getThemeIcon(), Icons.nightlight_round);
      expect(notifications, 1);

      provider.toggleTheme();
      expect(provider.themeMode, ThemeMode.light);
      expect(provider.getThemeIcon(), Icons.wb_sunny_outlined);
      expect(notifications, 2);
    });

    testWidgets('tapping under a dark system flips to light', (tester) async {
      final provider =
          createProvider(tester, systemBrightness: Brightness.dark);

      expect(provider.themeMode, ThemeMode.dark);
      provider.toggleTheme();
      expect(provider.themeMode, ThemeMode.light);
      expect(provider.getThemeIcon(), Icons.wb_sunny_outlined);
    });

    testWidgets('a session override holds while the system changes',
        (tester) async {
      final provider = createProvider(tester);
      provider.toggleTheme();
      expect(provider.themeMode, ThemeMode.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      expect(provider.themeMode, ThemeMode.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      expect(provider.themeMode, ThemeMode.dark);
    });

    testWidgets('override is session-only and load follows system again',
        (tester) async {
      final settings = memorySettings();
      final first = createProvider(tester, settings: settings);
      first.toggleTheme();
      expect(first.themeMode, ThemeMode.dark);

      final second = ThemeProvider(settingsRepository: settings);
      addTearDown(second.dispose);
      await second.load();

      expect(second.themeMode, ThemeMode.light);
      expect(second.getThemeIcon(), Icons.wb_sunny_outlined);
    });

    testWidgets('load restores the persisted accent colour', (tester) async {
      final settings = memorySettings();
      final provider = createProvider(tester, settings: settings);
      await provider.setAccentColor(accentColorOptions[1]);

      final reloaded = ThemeProvider(settingsRepository: settings);
      addTearDown(reloaded.dispose);
      await reloaded.load();

      expect(reloaded.accentColor, accentColorOptions[1]);
    });

    testWidgets('load ignores malformed seven-character accent color',
        (tester) async {
      final settings = memorySettings();
      await settings.setAccentColor('1FF5252');
      final provider = createProvider(tester, settings: settings);

      await provider.load();

      expect(provider.accentColor, accentColorOptions.first);
    });
  });
}
