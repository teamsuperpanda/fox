import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/about_page.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/app_version_text.dart';
import 'package:fox/widgets/view_options_sheet.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'test_helpers.dart';

/// The version and build declared in `pubspec.yaml`, which Flutter copies into
/// `PackageInfo` when it builds the app.
({String version, String build}) pubspecVersion() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final match =
      RegExp(r'^version:\s*(\S+)$', multiLine: true).firstMatch(pubspec);
  expect(match, isNotNull, reason: 'pubspec.yaml must declare a version');
  final parts = match!.group(1)!.split('+');
  return (version: parts.first, build: parts.length > 1 ? parts[1] : '0');
}

/// Stands in for the platform, which reports the value from `pubspec.yaml`.
void mockPackageInfo() {
  final version = pubspecVersion();
  PackageInfo.setMockInitialValues(
    appName: 'Fox',
    packageName: 'fox',
    version: version.version,
    buildNumber: version.build,
    buildSignature: '',
  );
}

/// Replaces the url_launcher platform channel, which the test harness lacks.
void setMockUrlLauncher(
  WidgetTester tester,
  bool Function(String url) launch,
) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method != 'launch') return null;
    return launch((call.arguments as Map)['url'] as String);
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

void main() {
  group('AppInfo', () {
    test('version and build follow pubspec.yaml', () async {
      mockPackageInfo();

      final info = await AppInfo.load();

      expect(info.version, pubspecVersion().version);
      expect(info.buildNumber, pubspecVersion().build);
    });

    test('repository and licence point at the real project', () {
      expect(AppInfo.repositoryUrl, 'https://github.com/teamsuperpanda/fox');
      expect(AppInfo.licenseName, 'PolyForm Noncommercial 1.0.0');
    });

    test('NOTICE lists every bundled direct dependency', () {
      final notice = File('NOTICE').readAsStringSync();
      final pubspec = File('pubspec.yaml').readAsLinesSync();
      final start = pubspec.indexOf('dependencies:');
      expect(start, isNonNegative, reason: 'pubspec must declare dependencies');
      final declared = <String>[];
      for (final line in pubspec.skip(start + 1)) {
        if (line.trim().isEmpty) continue;
        if (!line.startsWith('  ')) break;
        final match = RegExp('^  ([a-z0-9_]+):').firstMatch(line);
        if (match == null) continue;
        declared.add(match.group(1)!);
      }
      // The Flutter SDK entries are not pub packages; the SDK itself is listed
      // as a row of its own.
      for (final dependency in declared.where((d) => d != 'flutter')) {
        expect(
          notice.contains('`$dependency`'),
          isTrue,
          reason: '`$dependency` is in pubspec.yaml but not in NOTICE',
        );
      }
    });
  });

  group('AboutPage', () {
    setUp(mockPackageInfo);

    testWidgets('shows version, licence, source and privacy', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      final version = pubspecVersion();
      expect(find.text('Fox'), findsOneWidget);
      expect(
        find.text('Version ${version.version} (${version.build})'),
        findsOneWidget,
      );
      expect(find.text(AppInfo.repositoryUrl), findsOneWidget);
      expect(find.text(AppInfo.playStoreUrl), findsOneWidget);
      expect(find.text(AppInfo.appStoreUrl), findsOneWidget);
      expect(find.text(AppInfo.licenseName), findsOneWidget);
      expect(
        find.textContaining('Everything stays on this device'),
        findsOneWidget,
      );
      expect(find.text('Made by Team Super Panda'), findsOneWidget);
      expect(find.text('Open source licences'), findsOneWidget);
    });

    testWidgets('copy button copies the repository link', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The test harness has no clipboard, so the platform reply is mocked.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.copy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Link copied'), findsOneWidget);
    });

    testWidgets('reports a failed copy instead of "Link copied"',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(code: 'clipboard-unavailable');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.copy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Link copied'), findsNothing);
      expect(find.text('Could not copy the link'), findsOneWidget);
    });

    testWidgets('opens the repository, Play and App Store links',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final launched = <String>[];
      setMockUrlLauncher(tester, (url) {
        launched.add(url);
        return true;
      });

      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      // Tapping the URL text itself must launch: a selectable value would
      // keep the tap and the link would do nothing.
      for (final url in [
        AppInfo.repositoryUrl,
        AppInfo.playStoreUrl,
        AppInfo.appStoreUrl,
      ]) {
        await tester.tap(find.text(url));
        await tester.pump();
      }

      expect(launched, [
        AppInfo.repositoryUrl,
        AppInfo.playStoreUrl,
        AppInfo.appStoreUrl,
      ]);
      expect(find.text('Could not open the link'), findsNothing);
    });

    testWidgets('a refused launch shows a failure message', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      setMockUrlLauncher(tester, (_) => false);

      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      await tester.tap(find.text('Google Play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Could not open the link'), findsOneWidget);
    });

    testWidgets('licence page still opens when the version cannot be read',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      PackageInfo.setMockInitialValues(
        appName: 'Fox',
        packageName: 'fox',
        version: '',
        buildNumber: '',
        buildSignature: '',
      );

      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      await tester.tap(find.text('Open source licences'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('Version unavailable'), findsWidgets);
    });

    testWidgets('opens the bundled licence registry', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(buildTestApp(const AboutPage()));
      await tester.pump();

      await tester.tap(find.text('Open source licences'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(LicensePage), findsOneWidget);
    });
  });

  group('AppVersionText', () {
    testWidgets('falls back to a readable label when no version is reported',
        (tester) async {
      PackageInfo.setMockInitialValues(
        appName: 'Fox',
        packageName: 'fox',
        version: '',
        buildNumber: '',
        buildSignature: '',
      );

      await tester.pumpWidget(buildTestApp(const AppVersionText()));
      await tester.pump();

      expect(find.text('Version unavailable'), findsOneWidget);
    });
  });

  group('View options', () {
    testWidgets('offers About and asks the caller to open it', (tester) async {
      final controller = NotesController(MockRepository());
      await controller.load();
      Object? result;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showModalBottomSheet<Object?>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ViewOptionsSheet(
                      controller: controller,
                      accentColorOptions: accentColorOptions,
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -800),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();

      expect(result, ViewOptionsSheet.aboutRequest);
    });
  });
}
