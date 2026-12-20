import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/services/notes_controller.dart';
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

void main() {
  setUp(() => _mockVersion('3.0.0'));

  testWidgets('an update shows the changelog once and records the version',
      (tester) async {
    final repo = MockRepository();
    final controller = NotesController(repo);
    await controller.load();
    await controller.setFabAnimation(false);
    await controller.completeOnboarding();
    await controller.markSwipeHintShown();
    await controller.mutations.addOrUpdate(
      title: 'Existing',
      content: noteContent('Body'),
    );
    await controller.setLastSeenVersion('2.1.1');

    await tester.pumpWidget(buildTestApp(HomePage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text("What's new"), findsOneWidget);
    expect(find.text('v3.0.0'), findsOneWidget);
    expect(find.textContaining('Checklists, headings'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text("What's new"), findsNothing);
    expect(controller.lastSeenVersion, '3.0.0');
  });

  testWidgets('a fresh install seeds the version without a dialog',
      (tester) async {
    final controller = NotesController(MockRepository());
    await controller.load();
    await controller.setFabAnimation(false);

    await tester.pumpWidget(buildTestApp(HomePage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text("What's new"), findsNothing);
    expect(controller.lastSeenVersion, '3.0.0');
  });

  testWidgets('the home menu opens the changelog', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = NotesController(MockRepository());
    await controller.load();
    await controller.setFabAnimation(false);
    await controller.completeOnboarding();
    await controller.markSwipeHintShown();
    await controller.setLastSeenVersion('3.0.0');

    await tester.pumpWidget(buildTestApp(HomePage(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    expect(find.text("What's new"), findsOneWidget);
    await tester.tap(find.text("What's new"));
    await tester.pumpAndSettle();

    expect(find.text('v3.0.0'), findsOneWidget);
    expect(find.textContaining('Nested folders'), findsOneWidget);
  });
}
