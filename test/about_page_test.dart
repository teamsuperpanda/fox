import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/about_page.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/notes_controller.dart';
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

void main() {
  group('AppInfo', () {
    test('version and build follow pubspec.yaml', () async {
      mockPackageInfo();

      final info = await AppInfo.version();

      expect(info.version, pubspecVersion().version);
      expect(info.buildNumber, pubspecVersion().build);
    });

    test('repository and licence point at the real project', () {
      expect(AppInfo.repositoryUrl, 'https://github.com/teamsuperpanda/fox');
      expect(AppInfo.licenseName, 'PolyForm Noncommercial 1.0.0');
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
