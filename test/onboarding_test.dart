import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/onboarding_welcome.dart';

import 'test_helpers.dart';

/// Pumps past the dialog and card transitions without waiting for the FAB
/// wiggle, which never settles.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('OnboardingWelcome', () {
    late NotesController controller;

    setUp(() {
      controller = NotesController(MockRepository());
    });

    testWidgets('shows on a fresh install and not after Skip', (tester) async {
      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      expect(find.text('Welcome to Fox'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await _settle(tester);

      expect(find.text('Welcome to Fox'), findsNothing);
      expect(controller.onboardingComplete, isTrue);

      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      expect(find.text('Welcome to Fox'), findsNothing);
    });

    testWidgets('sample note is added and removed, real notes kept',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Real note', content: noteContent('keep me'));

      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      await tester.tap(find.text('Next'));
      await _settle(tester);
      await tester.tap(find.text('Next'));
      await _settle(tester);
      await tester.tap(find.text('Add a sample note'));
      await _settle(tester);

      expect(
        controller.notes.map((note) => note.title),
        contains('Welcome to Fox'),
      );
      expect(controller.onboardingComplete, isTrue);

      await tester.tap(find.text('Remove sample note'));
      await _settle(tester);

      expect(controller.notes.map((note) => note.title), ['Real note']);
      expect(find.text('Real note'), findsOneWidget);
    });
  });
}
