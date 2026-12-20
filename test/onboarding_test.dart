import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/welcome_gate.dart';
import 'package:fox/widgets/onboarding_welcome.dart';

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

/// Fails every settings write, so the onboarding flag cannot be persisted.
class _FailingSettings extends SettingsService {
  @override
  Future<void> save(Settings settings) async =>
      throw StateError('settings write failed');
}

/// Fails a note write that trashes the note, so removing the sample note
/// cannot succeed. The sample add itself still goes through.
class _FailingTrashRepository extends MockRepository {
  @override
  Future<void> upsert(Note note) async {
    if (note.deletedAt != null) {
      throw StateError('trash write failed');
    }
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

      expect(find.text('Welcome to Fox List'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await _settle(tester);

      expect(find.text('Welcome to Fox List'), findsNothing);
      expect(controller.onboardingComplete, isTrue);

      // A placeholder unmounts the gate, so the second one really runs its
      // initState and has to read the persisted flag rather than reuse state.
      await tester.pumpWidget(buildTestApp(const SizedBox()));
      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      expect(find.text('Welcome to Fox List'), findsNothing);
    });

    testWidgets('sample note is added and removed, real notes kept',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Real note', content: noteContent('keep me'));

      await _openLastCard(tester);
      await tester.tap(find.text('Add a sample note'));
      await _settle(tester);

      expect(
        controller.notes.map((note) => note.title),
        contains('Welcome to Fox List'),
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
        (note) => note.title == 'Welcome to Fox List',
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
        repo.notes.where((note) => note.title == 'Welcome to Fox List'),
        hasLength(1),
      );
    });

    testWidgets('a failed flag write still closes the welcome once',
        (tester) async {
      final failing = NotesController(
        MockRepository(),
        settingsRepository: _FailingSettings(),
      );
      await tester.pumpWidget(buildTestApp(WelcomeGate(controller: failing)));
      await _settle(tester);
      await _openLastCard(tester);

      await tester.tap(find.text('Add a sample note'));
      await _settle(tester);

      expect(find.text('Add a sample note'), findsNothing);
      expect(
        failing.notes.where((note) => note.title == 'Welcome to Fox List'),
        hasLength(1),
      );
      expect(failing.onboardingComplete, isFalse);
    });

    testWidgets('a failed sample removal is caught', (tester) async {
      final failing = NotesController(_FailingTrashRepository());
      await tester.pumpWidget(buildTestApp(WelcomeGate(controller: failing)));
      await _settle(tester);
      await _openLastCard(tester);

      await tester.tap(find.text('Add a sample note'));
      await _settle(tester);
      await tester.tap(find.text('Remove sample note'));
      await _settle(tester);

      // The throw travels from upsert through remove; the note staying put and
      // an empty trash prove the catch swallowed it.
      expect(tester.takeException(), isNull);
      expect(
        failing.notes.map((note) => note.title),
        contains('Welcome to Fox List'),
      );
      expect(failing.trash, isEmpty);
    });

    testWidgets('a close during the sample write pops the welcome once',
        (tester) async {
      final repo = _GatedRepository();
      final gated = NotesController(repo);

      await tester.pumpWidget(buildTestApp(WelcomeGate(controller: gated)));
      await _settle(tester);
      await _openLastCard(tester);

      await tester.tap(find.text('Add a sample note'));
      await tester.pump();

      // Skip is a second close path while the write is in flight; a second pop
      // would take the home page with it.
      await tester.tap(find.text('Skip'));
      await tester.pump();

      repo.gate.complete();
      await _settle(tester);
      await _settle(tester);

      expect(find.byType(OnboardingWelcome), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('the sample write disables both close controls',
        (tester) async {
      final repo = _GatedRepository();
      final gated = NotesController(repo);

      await tester.pumpWidget(buildTestApp(WelcomeGate(controller: gated)));
      await _settle(tester);
      await _openLastCard(tester);

      await tester.tap(find.text('Add a sample note'));
      await tester.pump();

      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Start writing'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Add a sample note'),
            )
            .onPressed,
        isNull,
      );

      repo.gate.complete();
      await _settle(tester);
      await _settle(tester);
    });

    testWidgets('the welcome is skipped when the library already has notes',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Imported', content: noteContent());

      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      expect(find.text('Welcome to Fox List'), findsNothing);
      expect(find.text('Imported'), findsOneWidget);
    });

    testWidgets('the system back gesture records the flag and closes',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(WelcomeGate(controller: controller)),
      );
      await _settle(tester);

      expect(find.text('Welcome to Fox List'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await _settle(tester);

      expect(find.text('Welcome to Fox List'), findsNothing);
      expect(controller.onboardingComplete, isTrue);
    });
  });
}
