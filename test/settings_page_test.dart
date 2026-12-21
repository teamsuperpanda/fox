import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/settings_page.dart';
import 'package:fox/widgets/data_transfer_section.dart';
import 'package:fox/widgets/language_picker_dialog.dart';
import 'package:fox/widgets/settings/about_settings_section.dart';
import 'package:fox/widgets/settings/appearance_settings_section.dart';
import 'package:fox/widgets/settings/language_settings_section.dart';
import 'package:fox/widgets/settings/settings_common.dart';
import 'package:fox/widgets/settings/sort_settings_section.dart';
import 'package:fox/widgets/settings/view_settings_section.dart';
import 'package:provider/provider.dart';

import 'test_helpers.dart';

Widget _scaffold(Widget child) => buildTestApp(
      Scaffold(body: SingleChildScrollView(child: child)),
    );

/// Settings service whose writes stay pending until [finish] completes, so a
/// test can dispose the section in the middle of a write.
///
/// Create it inside the test body: its completers must live in the test's
/// fake-async zone or the continuations never run.
class _BlockingSettingsService extends SettingsService {
  final started = Completer<void>();
  final finish = Completer<void>();

  Future<void> _blockThenApply(Future<void> Function() apply) async {
    if (!started.isCompleted) started.complete();
    await finish.future;
    await apply();
  }

  @override
  Future<void> setSortBy(String value) =>
      _blockThenApply(() => super.setSortBy(value));

  @override
  Future<void> setShowTags(bool show) =>
      _blockThenApply(() => super.setShowTags(show));
}

/// Settings service whose writes always fail.
class _FailingSettingsService extends SettingsService {
  @override
  Future<void> setSortBy(String value) async => throw StateError('disk full');

  @override
  Future<void> setShowTags(bool show) async => throw StateError('disk full');
}

void main() {
  group('SettingsPage', () {
    late NotesController controller;

    setUp(() {
      controller = NotesController(MockRepository());
    });

    testWidgets('shows every settings section', (tester) async {
      await tester.pumpWidget(
        buildTestApp(SettingsPage(controller: controller)),
      );

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Theme Color'), findsOneWidget);
      expect(find.text('Show Tags'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Sort By'), 200);
      expect(find.text('Sort By'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Language'), 200);
      expect(find.text('Language'), findsOneWidget);

      await tester.scrollUntilVisible(find.byType(DataTransferSection), 200);
      expect(find.byType(DataTransferSection), findsOneWidget);

      await tester.scrollUntilVisible(find.byType(AboutSettingsSection), 200);
      expect(find.byType(AboutSettingsSection), findsOneWidget);
    });

    testWidgets('selecting compact density persists it', (tester) async {
      await tester.pumpWidget(
        buildTestApp(SettingsPage(controller: controller)),
      );

      await tester.scrollUntilVisible(find.text('Compact'), 200);
      expect(find.text('List density'), findsOneWidget);

      await tester.ensureVisible(find.text('Compact'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compact'));
      await tester.pumpAndSettle();

      expect(controller.listDensity, Settings.compact);
      expect(controller.settings.density, Settings.compact);
    });
  });

  group('AppearanceSettingsSection', () {
    Finder swatches() => find.descendant(
          of: find.byType(AppearanceSettingsSection),
          matching: find.byType(GestureDetector),
        );

    void setPhoneSize(WidgetTester tester) {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('tapping a colour updates the theme provider', (tester) async {
      await tester.pumpWidget(
        _scaffold(
          AppearanceSettingsSection(accentColorOptions: accentColorOptions),
        ),
      );
      final provider = tester
          .element(find.byType(AppearanceSettingsSection))
          .read<ThemeProvider>();

      await tester.tap(swatches().at(1));
      await tester.pumpAndSettle();

      expect(provider.accentColor, accentColorOptions[1]);
    });

    testWidgets('card is full width, matching the other settings cards',
        (tester) async {
      setPhoneSize(tester);
      final controller = NotesController(MockRepository());
      await tester.pumpWidget(
        buildTestApp(SettingsPage(controller: controller)),
      );

      final appearanceCard = find.descendant(
        of: find.byType(AppearanceSettingsSection),
        matching: find.byType(Card),
      );
      final viewCard = find.descendant(
        of: find.byType(ViewSettingsSection),
        matching: find.byType(Card),
      );

      expect(tester.getSize(appearanceCard).width, 328);
      expect(
        tester.getSize(appearanceCard).width,
        tester.getSize(viewCard).width,
      );
    });

    testWidgets('lays out ten swatches as a compact 5x2 grid at 360 dp',
        (tester) async {
      setPhoneSize(tester);
      final controller = NotesController(MockRepository());
      await tester.pumpWidget(
        buildTestApp(SettingsPage(controller: controller)),
      );

      expect(swatches(), findsNWidgets(accentColorOptions.length));
      final topLefts = [
        for (var i = 0; i < accentColorOptions.length; i++)
          tester.getTopLeft(swatches().at(i)),
      ];
      final tops = topLefts.map((o) => o.dy).toSet();
      expect(tops.length, 2, reason: 'ten swatches fit in two rows');
      expect(topLefts.where((o) => o.dy == topLefts.first.dy).length, 5);

      for (var i = 0; i < accentColorOptions.length; i++) {
        final size = tester.getSize(swatches().at(i));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact grid does not overflow at 2x text scale',
        (tester) async {
      setPhoneSize(tester);
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AppearanceSettingsSection(
                accentColorOptions: accentColorOptions,
              ),
            ),
          ),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();

      expect(swatches(), findsNWidgets(accentColorOptions.length));
      for (var i = 0; i < accentColorOptions.length; i++) {
        final size = tester.getSize(swatches().at(i));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('exposes a labelled, selected semantics button per swatch',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _scaffold(
          AppearanceSettingsSection(accentColorOptions: accentColorOptions),
        ),
      );

      expect(find.bySemanticsLabel('Sage green'), findsOneWidget);
      final node = tester.getSemantics(find.bySemanticsLabel('Sage green'));
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      expect(node.flagsCollection.isButton, isTrue);
      handle.dispose();
    });
  });

  group('ViewSettingsSection', () {
    late SettingsService settings;
    late NotesController controller;

    setUp(() {
      settings = SettingsService();
      controller =
          NotesController(MockRepository(), settingsRepository: settings);
    });

    testWidgets('toggling show tags flips the rendered switch', (tester) async {
      await tester.pumpWidget(
        _scaffold(ViewSettingsSection(controller: controller)),
      );

      expect(_switchValue(tester, 'Show Tags'), isTrue);

      await tester.tap(find.text('Show Tags'));
      await tester.pumpAndSettle();

      expect(_switchValue(tester, 'Show Tags'), isFalse);
      expect(controller.showTags, isFalse);
      expect(settings.getShowTags(), isFalse);
    });

    testWidgets('toggling the tag filter flips the rendered switch',
        (tester) async {
      await tester.pumpWidget(
        _scaffold(ViewSettingsSection(controller: controller)),
      );

      expect(_switchValue(tester, 'Show Tag Filter'), isTrue);

      await tester.tap(find.text('Show Tag Filter'));
      await tester.pumpAndSettle();

      expect(_switchValue(tester, 'Show Tag Filter'), isFalse);
      expect(controller.showTagFilter, isFalse);
      expect(settings.settings.showTagFilter, isFalse);
    });

    testWidgets('toggling note previews flips the rendered switch',
        (tester) async {
      await tester.pumpWidget(
        _scaffold(ViewSettingsSection(controller: controller)),
      );

      expect(_switchValue(tester, 'Show Note Previews'), isTrue);

      await tester.tap(find.text('Show Note Previews'));
      await tester.pumpAndSettle();

      expect(_switchValue(tester, 'Show Note Previews'), isFalse);
      expect(controller.showContent, isFalse);
      expect(settings.getShowContent(), isFalse);
    });
  });

  group('SortSettingsSection', () {
    late SettingsService settings;
    late NotesController controller;

    setUp(() {
      settings = SettingsService();
      controller =
          NotesController(MockRepository(), settingsRepository: settings);
    });

    testWidgets('selecting a sort order moves the rendered radio',
        (tester) async {
      await tester.pumpWidget(
        _scaffold(SortSettingsSection(controller: controller)),
      );

      expect(_radioIcon(tester, 'Date (Newest First)'),
          Icons.radio_button_checked);
      expect(_radioIcon(tester, 'Title (A-Z)'), Icons.radio_button_off);

      await tester.tap(find.text('Title (A-Z)'));
      await tester.pumpAndSettle();

      expect(_radioIcon(tester, 'Title (A-Z)'), Icons.radio_button_checked);
      expect(_radioIcon(tester, 'Date (Newest First)'), Icons.radio_button_off);
      expect(controller.sortBy, SortBy.titleAsc);
      expect(settings.getSortBy(), 'titleAsc');
    });

    testWidgets('a failed sort write rolls the radio back and reports it',
        (tester) async {
      final controller = NotesController(
        MemoryRepo(),
        settingsRepository: _FailingSettingsService(),
      );
      await controller.load();
      await tester.pumpWidget(
        buildTestApp(
            Scaffold(body: SortSettingsSection(controller: controller))),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Title (A-Z)'));
      await tester.pumpAndSettle();

      expect(_radioIcon(tester, 'Date (Newest First)'),
          Icons.radio_button_checked);
      expect(_radioIcon(tester, 'Title (A-Z)'), Icons.radio_button_off);
      expect(find.textContaining('Could not save settings:'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Save failures', () {
    testWidgets('dismissing during a delayed switch write does not throw',
        (tester) async {
      final settings = _BlockingSettingsService();
      final controller =
          NotesController(MemoryRepo(), settingsRepository: settings);
      await controller.load();
      await tester.pumpWidget(
        _scaffold(ViewSettingsSection(controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Show Tags'));
      await tester.pump();
      await settings.started.future;

      await tester.pumpWidget(buildTestApp(const SizedBox.shrink()));
      await tester.pump();

      settings.finish.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('dismissing during a delayed sort write does not throw',
        (tester) async {
      final settings = _BlockingSettingsService();
      final controller =
          NotesController(MemoryRepo(), settingsRepository: settings);
      await controller.load();
      await tester.pumpWidget(
        buildTestApp(
            Scaffold(body: SortSettingsSection(controller: controller))),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Title (A-Z)'));
      await tester.pump();
      await settings.started.future;

      await tester.pumpWidget(buildTestApp(const SizedBox.shrink()));
      await tester.pump();

      settings.finish.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed write reports the save error', (tester) async {
      final controller = NotesController(
        MemoryRepo(),
        settingsRepository: _FailingSettingsService(),
      );
      await controller.load();
      await tester.pumpWidget(
        _scaffold(ViewSettingsSection(controller: controller)),
      );

      await tester.tap(find.text('Show Tags'));
      await tester.pumpAndSettle();

      expect(_switchValue(tester, 'Show Tags'), isTrue);
      expect(find.textContaining('Could not save settings:'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('LanguageSettingsSection', () {
    testWidgets('shows the system default and opens the language picker',
        (tester) async {
      await tester.pumpWidget(
        _scaffold(const LanguageSettingsSection()),
      );

      expect(find.text('System Default'), findsOneWidget);

      await tester.tap(find.text('System Default'));
      await tester.pumpAndSettle();

      expect(find.byType(LanguagePickerDialog), findsOneWidget);
    });

    testWidgets('displays the persisted locale', (tester) async {
      final settings = SettingsService();
      await settings.setLocale('fr');
      final localeProvider = LocaleProvider(settingsRepository: settings);
      await localeProvider.load();

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(body: const LanguageSettingsSection()),
          localeProvider: localeProvider,
        ),
      );

      expect(find.text('Français'), findsOneWidget);
    });
  });

  group('AboutSettingsSection', () {
    testWidgets('opens the licence page', (tester) async {
      await tester.pumpWidget(_scaffold(const AboutSettingsSection()));

      final licensesLabel =
          MaterialLocalizations.of(tester.element(find.byType(Scaffold)))
              .licensesPageTitle;
      expect(find.text(licensesLabel), findsOneWidget);

      await tester.tap(find.text(licensesLabel));
      await tester.pumpAndSettle();

      expect(find.byType(LicensePage), findsOneWidget);
    });
  });
}

/// The rendered [Switch] value of the switch row titled [title].
bool _switchValue(WidgetTester tester, String title) {
  final row = find.widgetWithText(SettingsSwitchTile, title);
  return tester
      .widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)))
      .value;
}

/// The selection icon of the radio row titled [title].
IconData? _radioIcon(WidgetTester tester, String title) {
  final row = find.widgetWithText(SettingsRadioTile, title);
  return tester
      .widget<Icon>(find.descendant(of: row, matching: find.byType(Icon)))
      .icon;
}
