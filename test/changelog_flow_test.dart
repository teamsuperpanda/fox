import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/services/changelog.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/changelog_dialog.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'test_helpers.dart';

void _mockVersion(String version) {
  PackageInfo.setMockInitialValues(
    appName: 'Fox',
    packageName: 'fox',
    version: version,
    buildNumber: '20',
    buildSignature: '',
  );
}

Future<NotesController> _homeController() async {
  final controller = NotesController(MockRepository());
  await controller.load();
  await controller.setFabAnimation(false);
  await controller.completeOnboarding();
  await controller.markSwipeHintShown();
  return controller;
}

void main() {
  setUp(() => _mockVersion('3.0.0'));

  testWidgets('launch never opens the changelog automatically', (tester) async {
    final controller = await _homeController();
    await controller.mutations.addOrUpdate(
      title: 'Existing',
      content: noteContent('Body'),
    );

    await tester.pumpWidget(buildTestApp(HomePage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text("What's new"), findsNothing);
    expect(find.byType(ChangelogPage), findsNothing);
    expect(find.byType(ChangelogDialog), findsNothing);
  });

  testWidgets('phone opens the changelog as a full screen page',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = await _homeController();

    await tester.pumpWidget(buildTestApp(HomePage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("What's new"));
    await tester.pumpAndSettle();

    expect(find.byType(ChangelogPage), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('v3.0.0'), findsOneWidget);
    expect(find.textContaining('Checklists, headings'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ChangelogPage), findsNothing);
  });

  testWidgets('tablet opens the changelog as a dialog', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = await _homeController();

    await tester.pumpWidget(buildTestApp(HomePage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip("What's new"));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(ChangelogPage), findsNothing);
    expect(find.text('v3.0.0'), findsOneWidget);
  });

  testWidgets('current version expands and older versions stay collapsed',
      (tester) async {
    const entries = [
      ChangelogEntry(
        version: '3.1.0',
        groups: [
          ChangelogGroup(title: 'Newest', items: ['Newest bullet']),
        ],
      ),
      ChangelogEntry(
        version: '3.0.0',
        groups: [
          ChangelogGroup(title: 'Older', items: ['Older bullet']),
        ],
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangelogEntriesView(entries: entries),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Newest bullet'), findsOneWidget);
    expect(find.text('Older bullet'), findsNothing);

    await tester.tap(find.text('v3.0.0'));
    await tester.pumpAndSettle();
    expect(find.text('Older bullet'), findsOneWidget);
  });
}
