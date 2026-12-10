import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/deep_links.dart';
import 'package:fox/services/notes_controller.dart';

import 'test_helpers.dart';

void main() {
  group('parseFoxLink', () {
    test('opens a new note', () {
      expect(parseFoxLink('fox://new'), isA<FoxNewNoteRoute>());
      expect(parseFoxLink('fox:new'), isA<FoxNewNoteRoute>());
    });

    test('opens the search field', () {
      expect(parseFoxLink('fox://search'), isA<FoxSearchRoute>());
    });

    test('carries the note id', () {
      final route = parseFoxLink(
        'fox://note/3f0a6a4e-9d1f-4a1f-8a01-2c9b7f5e1d33',
      );
      expect(
        route,
        isA<FoxNoteRoute>().having(
          (r) => r.id,
          'id',
          '3f0a6a4e-9d1f-4a1f-8a01-2c9b7f5e1d33',
        ),
      );
    });

    test('ignores an unknown route', () {
      expect(parseFoxLink('fox://elsewhere'), isNull);
      expect(parseFoxLink('fox://folder/work'), isNull);
      expect(parseFoxLink('https://example.com/note/abc'), isNull);
      expect(parseFoxLink('not a link'), isNull);
      expect(parseFoxLink(null), isNull);
    });

    test('ignores a malformed note id', () {
      expect(parseFoxLink('fox://note'), isNull);
      expect(parseFoxLink('fox://note/'), isNull);
      expect(parseFoxLink('fox://note/%20'), isNull);
      expect(parseFoxLink('fox://note/a/b'), isNull);
    });
  });

  group('resolveFoxAction', () {
    test('a stored note opens it', () async {
      final controller = NotesController(MockRepository());
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Linked',
        content: noteContent('linked body'),
      );
      final note = controller.notes.single;

      final action = resolveFoxAction(FoxNoteRoute(note.id), controller);

      expect(
        action,
        isA<OpenNoteAction>().having((a) => a.note.id, 'note id', note.id),
      );
    });

    test('an unknown id reports the note as missing', () async {
      final controller = NotesController(MockRepository());
      await controller.load();

      final action = resolveFoxAction(const FoxNoteRoute('gone'), controller);

      expect(
        action,
        isA<NoteNotFoundAction>().having((a) => a.id, 'id', 'gone'),
      );
    });

    test('the other routes need no note', () async {
      final controller = NotesController(MockRepository());
      await controller.load();

      expect(resolveFoxAction(const FoxNewNoteRoute(), controller),
          isA<OpenNewNoteAction>());
      expect(resolveFoxAction(const FoxSearchRoute(), controller),
          isA<OpenSearchAction>());
    });
  });

  group('HomePage link handler', () {
    late NotesController controller;
    late StreamController<String> links;

    setUp(() {
      controller = NotesController(MockRepository());
      links = StreamController<String>(sync: true);
    });

    tearDown(() => links.close());

    // The link handler waits for a frame, the page pushes a route, and the
    // route itself animates in, so each step needs its own pump.
    Future<void> sendLink(WidgetTester tester, String link) async {
      links.add(link);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> pumpHome(WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          HomePage(controller: controller, incomingLinks: links.stream),
        ),
      );
      await tester.pump();
    }

    testWidgets('a note link opens that note', (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Linked', content: noteContent());
      final note = controller.notes.single;
      await pumpHome(tester);

      await sendLink(tester, 'fox://note/${note.id}');

      expect(find.byType(NoteDetailPage), findsOneWidget);
    });

    testWidgets('a missing note reports it instead of opening an editor',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Linked', content: noteContent());
      await pumpHome(tester);

      await sendLink(tester, 'fox://note/gone');

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(find.text('Note not found'), findsOneWidget);
    });

    testWidgets('a new note link opens an empty editor', (tester) async {
      await controller.load();
      await pumpHome(tester);

      await sendLink(tester, 'fox://new');

      expect(find.byType(NoteDetailPage), findsOneWidget);
    });

    testWidgets('a search link opens the search field', (tester) async {
      await controller.load();
      await pumpHome(tester);

      await sendLink(tester, 'fox://search');

      expect(find.byType(TextField), findsOneWidget);
      expect(find.byIcon(Icons.clear), findsOneWidget);
    });

    testWidgets('a link schedules its own frame while the page is idle',
        (tester) async {
      // With the add-button animation off nothing else keeps drawing frames,
      // so a link that only waits for one would never run.
      await controller.setFabAnimation(false);
      await controller.load();
      await pumpHome(tester);
      expect(tester.binding.hasScheduledFrame, isFalse);

      links.add('fox://search');

      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump();
      await tester.pump();
      expect(find.byIcon(Icons.clear), findsOneWidget);
    });

    testWidgets('a link for an open note does not stack a second editor',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Linked', content: noteContent());
      final note = controller.notes.single;
      await pumpHome(tester);

      await sendLink(tester, 'fox://note/${note.id}');
      await sendLink(tester, 'fox://note/${note.id}');

      expect(find.byType(NoteDetailPage), findsOneWidget);
    });
  });
}
