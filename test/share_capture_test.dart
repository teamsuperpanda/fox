import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/home_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/share_capture.dart';
import 'package:fox/services/share_source.dart';
import 'package:fox/widgets/note_picker_dialog.dart';

import 'test_helpers.dart';

void main() {
  group('SharePayload.fromPlatform', () {
    test('reads, trims and normalises the shared items', () {
      final payload = SharePayload.fromPlatform({
        'items': ['  First line\r\nSecond  ', '', '   ', 'Second item'],
      });

      expect(payload, isNotNull);
      expect(payload!.items, ['First line\nSecond', 'Second item']);
      expect(payload.body, 'First line\nSecond\nSecond item');
    });

    test('ignores malformed payloads', () {
      expect(SharePayload.fromPlatform(null), isNull);
      expect(SharePayload.fromPlatform('text'), isNull);
      expect(SharePayload.fromPlatform({'items': 'not a list'}), isNull);
      expect(
          SharePayload.fromPlatform({
            'items': [1, null, {}]
          }),
          isNull);
      expect(
          SharePayload.fromPlatform({
            'items': ['', '  ']
          }),
          isNull);
    });

    test('a non-list item does not hide the valid ones', () {
      final payload = SharePayload.fromPlatform({
        'items': ['kept', 42, null],
      });

      expect(payload?.items, ['kept']);
    });
  });

  group('shareDraftFromPayload', () {
    test('uses the first line as title and keeps the text as the body', () {
      final draft = shareDraftFromPayload(
        const SharePayload(items: ['Shopping list\nMilk\nEggs']),
      );

      expect(draft, isNotNull);
      expect(draft!.title, 'Shopping list');
      expect(draft.body, 'Shopping list\nMilk\nEggs');
    });

    test('puts each shared item on its own line', () {
      final draft = shareDraftFromPayload(
        const SharePayload(items: ['one', 'two', 'three']),
      );

      expect(draft!.title, 'one');
      expect(draft.body, 'one\ntwo\nthree');
    });

    test('keeps a shared URL in the body', () {
      final draft = shareDraftFromPayload(
        const SharePayload(
          items: ['Read this', 'https://example.com/article'],
        ),
      );

      expect(draft!.body, contains('https://example.com/article'));
    });

    test('a URL-only share still has a title and a body', () {
      final draft = shareDraftFromPayload(
        const SharePayload(items: ['https://example.com/article']),
      );

      expect(draft!.title, 'https://example.com/article');
      expect(draft.body, 'https://example.com/article');
    });

    test('caps the title at the note title limit', () {
      final long = 'a' * 250;
      final draft = shareDraftFromPayload(SharePayload(items: [long]));

      expect(draft!.title.length, 200);
      expect(draft.body, long);
    });

    test('returns nothing for blank content', () {
      expect(shareDraftFromPayload(const SharePayload(items: ['  '])), isNull);
    });
  });

  group('NoteContentCodec share helpers', () {
    const codec = NoteContentCodec();

    test('fromPlainText makes an editable document', () {
      final content = codec.fromPlainText('Shared line\nSecond line');
      final document = codec.toDocument(content.deltaJson);

      expect(document.toPlainText(), 'Shared line\nSecond line\n');
      expect(content.plainText.trim(), 'Shared line\nSecond line');
    });

    test('fromPlainText of blank text is empty', () {
      expect(codec.fromPlainText('').deltaJson, isEmpty);
      expect(codec.fromPlainText('  \n ').deltaJson, isEmpty);
    });

    test('appendText keeps the existing body and adds a paragraph', () {
      final existing = codec.fromPlainText('Old body');
      final appended = codec.appendText(existing.deltaJson, 'Shared body');

      expect(appended.plainText, 'Old body\n\nShared body\n');
      expect(appended.hasContent, isTrue);
    });

    test('appendText starts fresh when the note is empty', () {
      final appended = codec.appendText('', 'Shared body');

      expect(appended.plainText, 'Shared body\n');
    });

    test('appendText around an image-only note adds a paragraph', () {
      final imageOnly = codec
          .fromDocument(
            Document.fromJson([
              {
                'insert': {'image': 'attachments/a.jpg'},
              },
              {'insert': '\n'},
            ]),
          )
          .deltaJson;
      final appended = codec.appendText(imageOnly, 'Shared body');

      expect(appended.plainText.trim(), 'Shared body');
      expect(appended.deltaJson, contains('attachments/a.jpg'));
    });
  });

  group('foxIncomingShares', () {
    const channel = MethodChannel(shareCaptureChannelName);

    testWidgets('drains a cold-start payload and receives a warm share',
        (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'listen') {
          return [
            {
              'items': ['cold start'],
            },
          ];
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final payloads = <SharePayload>[];
      final subscription = foxIncomingShares(channel: channel).listen(
        payloads.add,
      );
      await tester.pump();
      await tester.pump();
      expect(payloads.map((payload) => payload.body), ['cold start']);

      unawaited(
        messenger.handlePlatformMessage(
          shareCaptureChannelName,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('share', {
              'items': ['warm one', 'warm two'],
            }),
          ),
          (_) {},
        ),
      );
      await tester.pump();
      expect(payloads.last.items, ['warm one', 'warm two']);

      unawaited(subscription.cancel());
      await tester.pump();
      expect(calls, containsAllInOrder(['listen', 'stop']));
    });

    testWidgets('a malformed queued payload is skipped', (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listen') {
          return [
            'bad',
            {
              'items': ['good'],
            },
          ];
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final payloads = <SharePayload>[];
      final subscription = foxIncomingShares(channel: channel).listen(
        payloads.add,
      );
      await tester.pump();
      await tester.pump();
      addTearDown(subscription.cancel);

      expect(payloads.map((payload) => payload.body), ['good']);
    });

    testWidgets('no platform handler is an empty stream, not an error',
        (tester) async {
      final subscription = foxIncomingShares(channel: channel).listen((_) {});
      await tester.pump();
      addTearDown(subscription.cancel);

      expect(tester.takeException(), isNull);
    });
  });

  group('HomePage share capture', () {
    late MockRepository repo;
    late NotesController controller;
    late StreamController<SharePayload> shares;

    setUp(() {
      repo = MockRepository();
      controller = NotesController(repo);
      shares = StreamController<SharePayload>(sync: true);
    });

    tearDown(() => shares.close());

    Future<void> pumpHome(
      WidgetTester tester, {
      Size size = const Size(400, 800),
    }) async {
      // Phone surface: the default 800x600 hits main's 600 dp two pane layout.
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await controller.setFabAnimation(false);
      await tester.pumpWidget(
        buildTestApp(
          HomePage(controller: controller, incomingShares: shares.stream),
        ),
      );
      await tester.pump();
    }

    Future<void> sendShare(WidgetTester tester, SharePayload payload) async {
      shares.add(payload);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    String titleText(WidgetTester tester) => tester
        .widget<TextField>(
          find
              .descendant(
                of: find.byType(NoteDetailPage),
                matching: find.byType(TextField),
              )
              .first,
        )
        .controller!
        .text;

    String bodyText(WidgetTester tester) => tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller
        .document
        .toPlainText();

    testWidgets('a share opens the editor prefilled and saves only on confirm',
        (tester) async {
      await controller.load();
      await pumpHome(tester);

      await sendShare(
        tester,
        const SharePayload(items: ['Read later', 'https://example.com']),
      );

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(titleText(tester), 'Read later');
      expect(bodyText(tester), contains('https://example.com'));

      // Waiting through the autosave debounce writes nothing on its own.
      await tester.pump(const Duration(seconds: 1));
      expect(repo.notes, isEmpty);

      // Backgrounding the app must not persist an unconfirmed share either.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(repo.notes, isEmpty);

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(repo.notes.single.title, 'Read later');
      expect(repo.notes.single.plainText, contains('https://example.com'));
    });

    testWidgets(
        'closing an untouched shared draft without saving writes nothing',
        (tester) async {
      await controller.load();
      await pumpHome(tester);

      await sendShare(
        tester,
        const SharePayload(items: ['Unconfirmed', 'https://example.com']),
      );
      expect(find.byType(NoteDetailPage), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(repo.notes, isEmpty);
    });

    testWidgets('multiple shared items become one note with one item per line',
        (tester) async {
      await controller.load();
      await pumpHome(tester);

      await sendShare(
        tester,
        const SharePayload(items: ['First', 'Second', 'Third']),
      );

      expect(titleText(tester), 'First');
      expect(bodyText(tester), contains('First\nSecond\nThird'));

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(repo.notes.length, 1);
      expect(repo.notes.single.plainText, contains('First\nSecond\nThird'));
    });

    testWidgets('a share schedules its own frame while the page is idle',
        (tester) async {
      await controller.load();
      await pumpHome(tester);
      expect(tester.binding.hasScheduledFrame, isFalse);

      shares.add(const SharePayload(items: ['Idle share']));

      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NoteDetailPage), findsOneWidget);
    });

    testWidgets('add to existing appends to the chosen note after confirm',
        (tester) async {
      final existing = makeNote(
        id: 'existing',
        title: 'Existing note',
        content: noteContent('Old body').deltaJson,
      );
      repo.notes.add(existing);
      await controller.load();
      await pumpHome(tester);

      await sendShare(
        tester,
        const SharePayload(items: ['Fresh title', 'Shared body']),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Existing note'));
      await tester.pumpAndSettle();

      expect(titleText(tester), 'Existing note');
      expect(bodyText(tester), contains('Old body'));
      expect(bodyText(tester), contains('Shared body'));
      // The append is only a draft until the user saves.
      expect(repo.notes.length, 1);
      expect(controller.find('existing')!.plainText, isNot(contains('Shared')));

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(repo.notes.length, 1);
      final saved = controller.find('existing')!;
      expect(saved.plainText, contains('Old body'));
      expect(saved.plainText, contains('Shared body'));
    });

    testWidgets('add to existing refreshes a pushed editor already open',
        (tester) async {
      repo.notes.add(
        makeNote(
          id: 'existing',
          title: 'Existing note',
          content: noteContent('Old body').deltaJson,
        ),
      );
      await controller.load();
      await pumpHome(tester);

      await tester.tap(find.text('Existing note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsOneWidget);

      await sendShare(
        tester,
        const SharePayload(items: ['Fresh title', 'Shared body']),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage).last),
      );

      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NotePickerDialog),
          matching: find.text('Existing note'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(titleText(tester), 'Existing note');
      expect(bodyText(tester), contains('Old body'));
      expect(bodyText(tester), contains('Shared body'));
      expect(controller.find('existing')!.plainText, isNot(contains('Shared')));

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      final saved = controller.find('existing')!;
      expect(saved.plainText, contains('Old body'));
      expect(saved.plainText, contains('Shared body'));
    });

    testWidgets('add to existing keeps unsaved edits in a pushed editor',
        (tester) async {
      repo.notes.add(
        makeNote(
          id: 'existing',
          title: 'Existing note',
          content: noteContent('Old body').deltaJson,
        ),
      );
      await controller.load();
      await pumpHome(tester);

      await tester.tap(find.text('Existing note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsOneWidget);

      await tester.enterText(
        find
            .descendant(
              of: find.byType(NoteDetailPage),
              matching: find.byType(TextField),
            )
            .first,
        'Edited title',
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        editor.controller.document.length - 1,
        0,
        ' unsaved edit',
        null,
      );
      await tester.pump();

      await sendShare(
        tester,
        const SharePayload(items: ['Fresh title', 'Shared body']),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage).last),
      );

      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NotePickerDialog),
          matching: find.text('Existing note'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(titleText(tester), 'Edited title');
      expect(bodyText(tester), contains('Old body'));
      expect(bodyText(tester), contains('unsaved edit'));
      expect(bodyText(tester), contains('Shared body'));
      expect(controller.find('existing')!.plainText, isNot(contains('Shared')));

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      final saved = controller.find('existing')!;
      expect(saved.title, 'Edited title');
      expect(saved.plainText, contains('unsaved edit'));
      expect(saved.plainText, contains('Shared body'));
    });

    testWidgets('add to existing keeps unsaved edits in a tablet pane',
        (tester) async {
      repo.notes.add(
        makeNote(
          id: 'existing',
          title: 'Existing note',
          content: noteContent('Old body').deltaJson,
        ),
      );
      await controller.load();
      await pumpHome(tester, size: const Size(1024, 1366));

      await tester.tap(find.text('Existing note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsOneWidget);

      await tester.enterText(
        find
            .descendant(
              of: find.byType(NoteDetailPage),
              matching: find.byType(TextField),
            )
            .first,
        'Edited title',
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        editor.controller.document.length - 1,
        0,
        ' unsaved edit',
        null,
      );
      await tester.pump();

      await sendShare(
        tester,
        const SharePayload(items: ['Fresh title', 'Shared body']),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage).last),
      );

      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NotePickerDialog),
          matching: find.text('Existing note'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(titleText(tester), 'Edited title');
      expect(bodyText(tester), contains('Old body'));
      expect(bodyText(tester), contains('unsaved edit'));
      expect(bodyText(tester), contains('Shared body'));
      expect(controller.find('existing')!.plainText, isNot(contains('Shared')));

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      final saved = controller.find('existing')!;
      expect(saved.title, 'Edited title');
      expect(saved.plainText, contains('unsaved edit'));
      expect(saved.plainText, contains('Shared body'));
    });

    testWidgets('add to existing refreshes a tablet pane already open',
        (tester) async {
      repo.notes.add(
        makeNote(
          id: 'existing',
          title: 'Existing note',
          content: noteContent('Old body').deltaJson,
        ),
      );
      await controller.load();
      await pumpHome(tester, size: const Size(1024, 1366));

      await tester.tap(find.text('Existing note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsOneWidget);

      await sendShare(
        tester,
        const SharePayload(items: ['Fresh title', 'Shared body']),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage).last),
      );

      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NotePickerDialog),
          matching: find.text('Existing note'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(titleText(tester), 'Existing note');
      expect(bodyText(tester), contains('Old body'));
      expect(bodyText(tester), contains('Shared body'));
      expect(controller.find('existing')!.plainText, isNot(contains('Shared')));

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      final saved = controller.find('existing')!;
      expect(saved.plainText, contains('Old body'));
      expect(saved.plainText, contains('Shared body'));
    });

    testWidgets('choosing add to existing drops an edited shared draft',
        (tester) async {
      repo.notes.add(
        makeNote(
          id: 'existing',
          title: 'Existing note',
          content: noteContent().deltaJson,
        ),
      );
      await controller.load();
      await pumpHome(tester);

      await sendShare(
        tester,
        const SharePayload(items: ['Shared title', 'Shared body']),
      );
      await tester.enterText(
        find
            .descendant(
              of: find.byType(NoteDetailPage),
              matching: find.byType(TextField),
            )
            .first,
        'Edited draft',
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(repo.notes.any((note) => note.title == 'Edited draft'), isTrue);

      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Existing note'));
      await tester.pumpAndSettle();

      expect(repo.notes.any((note) => note.title == 'Edited draft'), isFalse);
      expect(repo.notes.length, 1);
    });

    testWidgets('the picker excludes the autosaved shared draft itself',
        (tester) async {
      repo.notes.add(
        makeNote(
          id: 'existing',
          title: 'Existing note',
          content: noteContent().deltaJson,
        ),
      );
      await controller.load();
      await pumpHome(tester);

      await sendShare(
        tester,
        const SharePayload(items: ['Shared title', 'Shared body']),
      );
      await tester.enterText(
        find
            .descendant(
              of: find.byType(NoteDetailPage),
              matching: find.byType(TextField),
            )
            .first,
        'Edited draft',
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(repo.notes.any((note) => note.title == 'Edited draft'), isTrue);

      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      await tester.tap(find.text(l10n.addToExistingNote));
      await tester.pumpAndSettle();

      final picker = find.byType(NotePickerDialog);
      expect(
        find.descendant(of: picker, matching: find.text('Edited draft')),
        findsNothing,
      );
      expect(
        find.descendant(of: picker, matching: find.text('Existing note')),
        findsOneWidget,
      );
    });

    testWidgets('a blank share leaves the page alone', (tester) async {
      await controller.load();
      await pumpHome(tester);

      shares.add(const SharePayload(items: ['  ']));
      await tester.pump();
      await tester.pump();

      expect(find.byType(NoteDetailPage), findsNothing);
    });
  });
}
