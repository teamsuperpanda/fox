import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/deep_link_source.dart';
import 'package:fox/services/deep_links.dart';
import 'package:fox/services/notes_controller.dart';

import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseFoxLink', () {
    test('opens a new note', () {
      expect(parseFoxLink('fox://new'), isA<FoxNewNoteRoute>());
      expect(parseFoxLink('fox:new'), isA<FoxNewNoteRoute>());
    });

    test('opens the search field', () {
      expect(parseFoxLink('fox://search'), isA<FoxSearchRoute>());
    });

    test('opens the pinned filter', () {
      expect(parseFoxLink('fox://pinned'), isA<FoxPinnedRoute>());
      expect(parseFoxLink('fox:pinned'), isA<FoxPinnedRoute>());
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

      expect(
        resolveFoxAction(const FoxNewNoteRoute(), controller),
        isA<OpenNewNoteAction>(),
      );
      expect(
        resolveFoxAction(const FoxSearchRoute(), controller),
        isA<OpenSearchAction>(),
      );
      expect(
        resolveFoxAction(const FoxPinnedRoute(), controller),
        isA<OpenPinnedAction>(),
      );
    });
  });

  group('app-icon shortcuts', () {
    test('maps shortcut ids to the shared fox:// routes', () {
      expect(parseFoxLink(foxShortcutLink('new_note')), isA<FoxNewNoteRoute>());
      expect(parseFoxLink(foxShortcutLink('search')), isA<FoxSearchRoute>());
      expect(parseFoxLink(foxShortcutLink('pinned')), isA<FoxPinnedRoute>());
      expect(foxShortcutLink('unknown'), isNull);
      expect(foxShortcutLink(null), isNull);
    });

    test('merges deep links and shortcuts', () async {
      final links = StreamController<String>(sync: true);
      final shortcuts = StreamController<String>(sync: true);
      final seen = <String>[];
      final sub = mergeFoxLinks(
        links.stream,
        shortcuts.stream,
      ).listen(seen.add);

      links.add('fox://search');
      shortcuts.add('fox://new');
      await Future<void>.delayed(Duration.zero);
      expect(seen, ['fox://search', 'fox://new']);

      await links.close();
      await shortcuts.close();
      await sub.cancel();
    });

    test('cold start shortcut is emitted when Dart starts listening', () async {
      const channel = MethodChannel('test/fox_shortcuts_cold');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getPendingShortcuts') return ['new_note'];
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final links = <String>[];
      final sub = foxShortcutLinks(channel: channel).listen(links.add);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(links, ['fox://new']);
      await sub.cancel();
    });

    test('warm shortcut arrives on the same stream', () async {
      const channel = MethodChannel('test/fox_shortcuts_warm');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getPendingShortcuts') return <String>[];
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final links = <String>[];
      final sub = foxShortcutLinks(channel: channel).listen(links.add);
      await Future<void>.delayed(Duration.zero);
      expect(links, isEmpty);

      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('shortcut', 'search'),
        ),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(links, ['fox://search']);
      await sub.cancel();
    });

    test('unknown shortcut ids are ignored', () async {
      const channel = MethodChannel('test/fox_shortcuts_unknown');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getPendingShortcuts') return ['elsewhere'];
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final links = <String>[];
      final sub = foxShortcutLinks(channel: channel).listen(links.add);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('shortcut', 'other'),
        ),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(links, isEmpty);
      await sub.cancel();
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

    testWidgets('a pinned link filters the list to pinned notes', (
      tester,
    ) async {
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Pinned',
        content: noteContent(),
      );
      await controller.mutations.addOrUpdate(
        title: 'Loose',
        content: noteContent(),
      );
      final pinned = controller.notes.firstWhere((n) => n.title == 'Pinned');
      await controller.mutations.setPinned(pinned.id, true);
      await pumpHome(tester);

      await sendLink(tester, 'fox://pinned');

      expect(controller.filters.pinnedOnly, isTrue);
      expect(find.text('Pinned'), findsWidgets);
      expect(find.text('Loose'), findsNothing);
    });

    testWidgets('a shortcut queued before the page mounts opens its screen',
        (tester) async {
      await controller.load();
      // A cold-start launch link can already be waiting before HomePage listens.
      links.add('fox://search');

      await tester.pumpWidget(
        buildTestApp(
          HomePage(
            controller: controller,
            incomingLinks: links.stream,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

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
