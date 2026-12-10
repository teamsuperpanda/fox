import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/welcome_gate.dart';

import 'test_helpers.dart';

/// Pumps past the dialog and card transitions without waiting for the FAB
/// wiggle, which never settles.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Holds every note write until [gate] completes, so a second tap lands while
/// the first one is still in flight.
class _GatedRepository extends MockRepository {
  final gate = Completer<void>();

  @override
  Future<void> upsert(Note note) async {
    await gate.future;
    await super.upsert(note);
  }
}

Future<void> _openLastCard(WidgetTester tester) async {
  await tester.tap(find.text('Next'));
  await _settle(tester);
  await tester.tap(find.text('Next'));
  await _settle(tester);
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

      await _openLastCard(tester);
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

    testWidgets('the sample note lands in the filtered folder', (tester) async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final work = controller.folders.single;
      await controller.setSelectedFolder(work.id);

      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);
      await _openLastCard(tester);

      await tester.tap(find.text('Add a sample note'));
      await _settle(tester);

      // The list is filtered to Work, so a sample left unfiled would be missing
      // here even though the snackbar claims it was added.
      final sample = controller.notes.singleWhere(
        (note) => note.title == 'Welcome to Fox',
      );
      expect(sample.folderId, work.id);
    });

    testWidgets('a double tap adds one sample note', (tester) async {
      final repo = _GatedRepository();
      final gated = NotesController(repo);

      await tester.pumpWidget(buildTestApp(WelcomeGate(controller: gated)));
      await _settle(tester);
      await _openLastCard(tester);

      await tester.tap(find.text('Add a sample note'));
      await tester.pump();
      await tester.tap(find.text('Add a sample note'));
      await tester.pump();

      repo.gate.complete();
      await _settle(tester);

      expect(
        repo.notes.where((note) => note.title == 'Welcome to Fox'),
        hasLength(1),
      );
    });

    testWidgets('the system back gesture records the flag and closes',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      expect(find.text('Welcome to Fox'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await _settle(tester);

      expect(find.text('Welcome to Fox'), findsNothing);
      expect(controller.onboardingComplete, isTrue);
    });
  });
}
