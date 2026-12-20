import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:image_picker/image_picker.dart';
import 'test_helpers.dart';

class FailingSaveRepository extends MockRepository {
  @override
  Future<void> upsert(Note note) async {
    throw Exception('save failed');
  }
}

class FailingDeleteRepository extends MockRepository {
  bool failing = false;

  @override
  Future<void> upsert(Note note) async {
    if (failing) throw Exception('delete failed');
    await super.upsert(note);
  }

  @override
  Future<void> delete(String id) async {
    if (failing) throw Exception('delete failed');
    await super.delete(id);
  }
}

class CountingRepository extends MockRepository {
  int upsertCount = 0;

  @override
  Future<void> upsert(Note note) async {
    upsertCount++;
    await super.upsert(note);
  }
}

class DelayedRepository extends MockRepository {
  final Completer<void> upsertCompleter = Completer<void>();
  final Completer<void> deleteCompleter = Completer<void>();

  bool deferUpsertOnDelete = false;

  @override
  Future<void> upsert(Note note) async {
    await upsertCompleter.future;
    if (deferUpsertOnDelete) await deleteCompleter.future;
    await super.upsert(note);
  }

  @override
  Future<void> delete(String id) async {
    await deleteCompleter.future;
    await super.delete(id);
  }
}

class GatedRepository extends MockRepository {
  final List<Completer<void>> writes = [];

  @override
  Future<void> upsert(Note note) async {
    final completer = Completer<void>();
    writes.add(completer);
    await completer.future;
    await super.upsert(note);
  }
}

/// Parks only archive writes, so a test can tap a second action while the
/// first one is still in flight.
class ArchiveGateRepository extends MockRepository {
  final List<Completer<void>> archiveWrites = [];
  bool gate = false;

  @override
  Future<void> upsert(Note note) async {
    if (gate && note.archivedAt != null) {
      final completer = Completer<void>();
      archiveWrites.add(completer);
      await completer.future;
    }
    await super.upsert(note);
  }
}

class GatedUpsertRepository extends MockRepository {
  final Completer<void> upsertCompleter = Completer<void>();

  @override
  Future<void> upsert(Note note) async {
    await upsertCompleter.future;
    await super.upsert(note);
  }
}

Document headingAndCodeDocument() => Document.fromJson([
      {
        'insert': 'Title\n',
        'attributes': {'header': 1}
      },
      {
        'insert': 'Code\n',
        'attributes': {'code-block': true}
      },
    ]);

/// The stored content string for [headingAndCodeDocument].
String headingAndCodeContent() =>
    const NoteContentCodec().fromDocument(headingAndCodeDocument()).deltaJson;

class RecordingImagePicker extends ImagePicker {
  ImageSource? lastSource;
  bool? lastRequestFullMetadata;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    lastSource = source;
    lastRequestFullMetadata = requestFullMetadata;
    return null;
  }
}

void main() {
  group('NoteDetailPage - Basic Tests', () {
    test('Note copyWith updates pinned state', () {
      final original = makeNote(id: 'test', title: 'Title');

      final updated = original.copyWith(pinned: true);
      expect(updated.pinned, isTrue);
      expect(updated.id, equals('test'));
    });

    test('Note copyWith preserves other fields', () {
      final now = DateTime.now();
      final original = makeNote(id: 'test', title: 'Title', updatedAt: now);

      final updated = original.copyWith(pinned: true);
      expect(updated.title, equals('Title'));
      expect(updated.updatedAt, equals(now));
    });
  });

  group('NoteDetailPage - Controller Tests', () {
    late MockRepository mockRepo;
    late NotesController controller;

    setUp(() {
      mockRepo = MockRepository();
      controller = NotesController(mockRepo);
    });

    test('controller adds new note', () async {
      await controller.mutations.addOrUpdate(
        title: 'New Note',
        content: noteContent(),
      );

      expect(mockRepo.notes.length, equals(1));
      expect(mockRepo.notes.first.title, equals('New Note'));
    });

    test('controller updates existing note', () async {
      final originalNote = makeNote(id: 'test-id', title: 'Original');

      mockRepo.notes.add(originalNote);

      await controller.mutations.addOrUpdate(
        id: 'test-id',
        title: 'Updated',
        content: noteContent(),
        pinned: true,
      );

      expect(mockRepo.notes.length, equals(1));
      expect(mockRepo.notes.first.title, equals('Updated'));
      expect(mockRepo.notes.first.pinned, isTrue);
    });

    test('controller saves pinned state', () async {
      await controller.mutations.addOrUpdate(
        title: 'Pinned Note',
        content: noteContent(),
        pinned: true,
      );

      final saved = mockRepo.notes.first;
      expect(saved.pinned, isTrue);
      expect(saved.title, equals('Pinned Note'));
    });

    test('controller allows title-only notes', () async {
      await controller.mutations.addOrUpdate(
        title: 'Title Only',
        content: noteContent(),
      );

      expect(mockRepo.notes.length, equals(1));
      expect(mockRepo.notes.first.title, equals('Title Only'));
    });
  });

  group('NoteDetailPage - Widget Tests', () {
    late MockRepository mockRepo;
    late NotesController controller;

    setUp(() {
      mockRepo = MockRepository();
      controller = NotesController(mockRepo);
    });

    testWidgets('creates note with title', (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(mockRepo.notes.length, 0);
    });

    testWidgets('a title over the limit is not saved', (tester) async {
      await controller.load();
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.enterText(
        find.byType(TextField).first,
        'a' * (AppConstants.maxTitleLength + 1),
      );
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(
        find.text(
            'Too long: maximum ${AppConstants.maxTitleLength} characters'),
        findsOneWidget,
      );
      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(mockRepo.notes, isEmpty);
    });

    testWidgets('a pre-existing long title is shown and can be shortened',
        (tester) async {
      final longTitle = 'a' * (AppConstants.maxTitleLength + 50);
      final note = makeNote(id: 'long', title: longTitle);
      mockRepo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );

      expect(find.text(longTitle), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Short title');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(controller.find('long')?.title, 'Short title');
    });

    testWidgets('a tag over the limit is rejected', (tester) async {
      await controller.load();
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).last,
        'a' * (AppConstants.maxTagLength + 1),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(
        find.text('Too long: maximum ${AppConstants.maxTagLength} characters'),
        findsOneWidget,
      );
      expect(find.byType(Chip), findsNothing);
    });

    testWidgets('a pre-existing over-limit tag stays editable', (tester) async {
      final longTag = 'a' * (AppConstants.maxTagLength + 5);
      final note = makeNote(id: 'long-tag', title: 'Note', tags: [longTag]);
      mockRepo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, 'Edited');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(controller.find('long-tag')?.title, 'Edited');
      expect(controller.find('long-tag')?.tags, contains(longTag));
    });

    testWidgets('new note is saved in the folder it was started from',
        (tester) async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final folderId = controller.folders.first.id;

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(controller: controller, initialFolderId: folderId),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'Filed note');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(mockRepo.notes.single.folderId, folderId);
    });

    testWidgets('new note with no initial folder is saved unfiled',
        (tester) async {
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, 'Loose note');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(mockRepo.notes.single.folderId, isNull);
    });

    testWidgets('share action offers markdown, text and html', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(
            controller: controller,
            showToolbar: false,
          ),
        ),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byIcon(Icons.share_outlined));
      await tester.pumpAndSettle();

      expect(find.text(l10n.shareNote), findsOneWidget);
      expect(find.text(l10n.shareAsMarkdown), findsOneWidget);
      expect(find.text(l10n.shareAsPlainText), findsOneWidget);
      expect(find.text(l10n.shareAsHtml), findsOneWidget);
    });

    testWidgets('shows error for empty title save', (tester) async {
      final existingNote = makeNote(id: 'existing', title: 'Existing');
      mockRepo.notes.add(existingNote);

      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(existing: existingNote, controller: controller)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, '');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.save));
      await tester.pump();

      expect(find.textContaining(l10n.noteCannotBeEmpty), findsOneWidget);
      expect(mockRepo.notes.length, 1);
    });

    testWidgets('toolbar link button opens the add link dialog',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      expect(find.byIcon(Icons.link), findsOneWidget);

      await tester.tap(find.byIcon(Icons.link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(l10n.linkAddLabel), findsOneWidget);
      expect(find.text(l10n.invalidUrl), findsNothing);
      // Nothing to visit or remove before a link has been added.
      expect(find.text(l10n.openLinkAction), findsNothing);
      expect(find.text(l10n.removeLink), findsNothing);
    });

    testWidgets('a link added in the dialog is stored and survives a save',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Fox site',
        const TextSelection.collapsed(offset: 8),
      );
      editor.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 8),
        ChangeSource.local,
      );

      await tester.tap(find.byIcon(Icons.link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(find.byType(TextFormField), 'https://fox.example');
      await tester.tap(find.text(l10n.linkApply));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(find.byType(TextField).first, 'Linked note');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      final stored = jsonDecode(mockRepo.notes.single.content) as List;
      expect(
        stored.any(
          (op) =>
              op is Map &&
              (op['attributes'] as Map?)?['link'] == 'https://fox.example',
        ),
        isTrue,
      );
    });

    testWidgets(
        'visiting a non-web link from the dialog asks first and then '
        'launches through the injected launcher', (tester) async {
      final launched = <Uri>[];
      final note = makeNote(
        id: 'tel',
        title: 'Call',
        content: const NoteContentCodec()
            .fromDocument(
              Document.fromJson([
                {
                  'insert': 'Call us',
                  'attributes': {'link': 'tel:12345'},
                },
                {'insert': '\n'},
              ]),
            )
            .deltaJson,
      );
      mockRepo.notes.add(note);

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(
            existing: note,
            controller: controller,
            linkLauncher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 3),
        ChangeSource.local,
      );

      await tester.tap(find.byIcon(Icons.link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l10n.linkEditLabel), findsOneWidget);

      await tester.tap(find.text(l10n.openLinkAction));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(l10n.openLinkConfirm('tel:12345')), findsOneWidget);
      expect(launched, isEmpty);

      await tester.tap(find.text(l10n.cancel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(launched, isEmpty);

      await tester.tap(find.byIcon(Icons.link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(l10n.openLinkAction));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(l10n.openLinkAction).last);
      await tester.pump();

      expect(launched, hasLength(1));
      expect(launched.single.scheme, 'tel');
    });

    testWidgets('renders checklist items and keeps them on save',
        (tester) async {
      const content = '{"ops":['
          '{"insert":"Milk"},'
          r'{"insert":"\n","attributes":{"list":"checked"}},'
          '{"insert":"Eggs"},'
          r'{"insert":"\n","attributes":{"list":"unchecked"}}'
          ']}';
      final note = makeNote(
        id: 'checklist',
        title: 'Shopping',
        content: content,
      );
      mockRepo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byIcon(Icons.check_box), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(mockRepo.notes.single.content, contains('"list":"checked"'));
      expect(mockRepo.notes.single.content, contains('"list":"unchecked"'));
    });

    testWidgets('tints the editor for all eight note colours', (tester) async {
      final tints = <Color>{};
      for (final hex in noteColorOptions.skip(1)) {
        final note = makeNote(id: 'colour', title: 'Colour', color: hex);
        await tester.pumpWidget(
          buildTestApp(
            NoteDetailPage(
              key: ValueKey(hex),
              existing: note,
              controller: controller,
              showToolbar: false,
            ),
          ),
        );
        await tester.pump();

        final tintFinder = find.byKey(const ValueKey('note-editor-tint'));
        expect(tintFinder, findsOneWidget, reason: hex);
        final container = tester.widget<AnimatedContainer>(tintFinder);
        final tint = (container.decoration! as BoxDecoration).color!;
        final theme = Theme.of(tester.element(tintFinder));
        final scheme = theme.colorScheme;

        expect(tint, isNot(theme.scaffoldBackgroundColor), reason: hex);
        tints.add(tint);
        expect(
          contrastRatio(scheme.onSurface, tint),
          greaterThanOrEqualTo(4.5),
          reason: hex,
        );

        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tints, hasLength(8),
          reason: 'each colour must render its own tint');
    });

    testWidgets('default note editor matches the app scaffold surface',
        (tester) async {
      final note = makeNote(id: 'plain', title: 'Plain');

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(
            existing: note, controller: controller, showToolbar: false)),
      );
      await tester.pump();

      final tintFinder = find.byKey(const ValueKey('note-editor-tint'));
      final container = tester.widget<AnimatedContainer>(tintFinder);
      final color = (container.decoration! as BoxDecoration).color!;

      expect(
          color, Theme.of(tester.element(tintFinder)).scaffoldBackgroundColor);

      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('pin button shows correct state', (tester) async {
      final note = makeNote(title: '');

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(
            existing: note, controller: controller, showToolbar: false)),
      );

      expect(find.byIcon(Icons.push_pin_outlined), findsOneWidget);
    });

    testWidgets('pin button shows pinned state', (tester) async {
      final note = makeNote(title: '', pinned: true);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(
            existing: note, controller: controller, showToolbar: false)),
      );

      expect(find.byIcon(Icons.push_pin), findsOneWidget);
    });

    testWidgets('a colour swatch marks the draft dirty and autosaves it',
        (tester) async {
      final note = makeNote(id: 'tint', title: 'Tint me');
      mockRepo.notes.add(note);
      await controller.load();
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(
            existing: note, controller: controller, showToolbar: false)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byTooltip(l10n.noteColour));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(l10n.noteColourRed));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byIcon(Icons.circle), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(mockRepo.notes.single.color, noteColorOptions[1]);
      handle.dispose();
    });

    testWidgets('tapping the current colour fires no haptic', (tester) async {
      var haptics = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics++;
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final note =
          makeNote(id: 'tint', title: 'Tint me', color: noteColorOptions[1]);
      mockRepo.notes.add(note);
      await controller.load();
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(
            existing: note, controller: controller, showToolbar: false)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byTooltip(l10n.noteColour));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(l10n.noteColourRed));
      await tester.pumpAndSettle();

      expect(haptics, 0);
      handle.dispose();
    });

    testWidgets('the folder picker moves the note to the chosen folder',
        (tester) async {
      final note = makeNote(id: 'movable', title: 'Move me');
      mockRepo.notes.add(note);
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final folderId = controller.folders.single.id;

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(
            existing: note, controller: controller, showToolbar: false)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byTooltip(l10n.folder));
      await tester.pumpAndSettle();
      expect(find.text(l10n.moveToFolder), findsOneWidget);

      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      // The move is a metadata edit, so it autosaves like a text edit.
      expect(find.byIcon(Icons.folder), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(mockRepo.notes.single.folderId, folderId);
    });

    testWidgets('tags dialog allows adding and removing tags', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(controller: controller, showToolbar: false)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pumpAndSettle();

      expect(find.text(l10n.manageTags), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, l10n.newTag), 'test-tag');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('test-tag'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, l10n.newTag), 'another-tag');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('another-tag'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.cancel).first);
      await tester.pumpAndSettle();

      expect(find.text('test-tag'), findsNothing);
      expect(find.text('another-tag'), findsOneWidget);

      await tester.tap(find.text(l10n.close));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Tagged Note');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(mockRepo.notes.length, 1);
      expect(mockRepo.notes.first.tags, contains('another-tag'));
    });

    testWidgets('save failure keeps user on page and offers retry',
        (tester) async {
      final failingRepo = FailingSaveRepository();
      final failingController = NotesController(failingRepo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: failingController)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.enterText(find.byType(TextField).first, 'Will Fail');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(failingRepo.notes, isEmpty);
      expect(find.text(l10n.retry), findsOneWidget);
      expect(
        find.text(l10n.errorSavingNote('Exception: save failed')),
        findsOneWidget,
      );

      await tester.tap(find.text(l10n.retry));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(failingRepo.notes, isEmpty);
    });

    testWidgets('save in flight shows saving state and blocks extra pops',
        (tester) async {
      final delayedRepo = DelayedRepository();
      final delayedController = NotesController(delayedRepo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: delayedController)),
      );

      await tester.enterText(find.byType(TextField).first, 'Still Saving');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.save));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.save), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.byType(NoteDetailPage), findsOneWidget);

      delayedRepo.upsertCompleter.complete();
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(delayedRepo.notes, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('save pops only after awaited write success', (tester) async {
      final delayedRepo = DelayedRepository();
      final delayedController = NotesController(delayedRepo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: delayedController)),
      );

      await tester.enterText(find.byType(TextField).first, 'Delayed Save');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.save));
      await tester.pump();

      expect(find.byType(NoteDetailPage), findsOneWidget);

      delayedRepo.upsertCompleter.complete();
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
    });

    testWidgets('delete failure does not pop detail page', (tester) async {
      final failingRepo = FailingDeleteRepository();
      final failingController = NotesController(failingRepo);

      await failingController.load();
      await failingController.mutations.addOrUpdate(
        title: 'Delete Me',
        content: noteContent(),
      );
      final existing = failingController.notes.first;

      failingRepo.failing = true;

      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(existing: existing, controller: failingController)),
      );

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pump();

      expect(find.textContaining('Error deleting note'), findsOneWidget);
      expect(find.byType(NoteDetailPage), findsOneWidget);
    });

    testWidgets('archive refuses an emptied note and says why', (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Only Title', content: noteContent());
      final note = controller.notes.single;

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Note cannot be empty'), findsOneWidget);
      expect(controller.notes, hasLength(1));
      expect(controller.archivedNotes, isEmpty);
    });

    testWidgets('archive refuses an over-long title and says why',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Short', content: noteContent());
      final note = controller.notes.single;

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );

      await tester.enterText(
        find.byType(TextField).first,
        'a' * (AppConstants.maxTitleLength + 1),
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pumpAndSettle();

      expect(
        find.text(
            'Too long: maximum ${AppConstants.maxTitleLength} characters'),
        findsOneWidget,
      );
      expect(controller.archivedNotes, isEmpty);
    });

    testWidgets('archive reports a failed save instead of doing nothing',
        (tester) async {
      final failingRepo = FailingDeleteRepository();
      final failingController = NotesController(failingRepo);
      await failingController.load();
      await failingController.mutations
          .addOrUpdate(title: 'Fails', content: noteContent());
      final note = failingController.notes.single;
      failingRepo.failing = true;

      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(existing: note, controller: failingController)),
      );

      await tester.enterText(find.byType(TextField).first, 'Fails edited');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('Error saving note'), findsOneWidget);
      expect(failingController.archivedNotes, isEmpty);
    });

    testWidgets('archive flushes pending edits and keeps the note archived',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Original', content: noteContent());
      final note = controller.notes.single;

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, 'Edited');
      // Inside the autosave debounce, so only the archive flush can save it.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pumpAndSettle();

      expect(controller.notes, isEmpty);
      expect(controller.archivedNotes.single.title, 'Edited');
      final stored = (await mockRepo.getAll()).single;
      expect(stored.title, 'Edited');
      expect(stored.archivedAt, isNotNull);
    });

    testWidgets('archiving from the editor leaves an Undo on the list',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Shelved', content: noteContent());
      final note = controller.notes.single;

      await tester.pumpWidget(
        buildTestApp(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => NoteDetailPage(
                        existing: note,
                        controller: controller,
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pumpAndSettle();

      expect(controller.archivedNotes, hasLength(1));
      expect(find.text('Note archived'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('a second archive tap while the first is in flight is ignored',
        (tester) async {
      final gatedRepo = ArchiveGateRepository();
      final gatedController = NotesController(gatedRepo);
      await gatedController.load();
      await gatedController.mutations
          .addOrUpdate(title: 'Gated', content: noteContent());
      final note = gatedController.notes.single;
      gatedRepo.gate = true;

      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(existing: note, controller: gatedController)),
      );

      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.archive_outlined));
      await tester.pump();

      expect(gatedRepo.archiveWrites, hasLength(1));

      gatedRepo.archiveWrites.single.complete();
      await tester.pumpAndSettle();

      expect(gatedController.archivedNotes, hasLength(1));
      expect(gatedRepo.archiveWrites, hasLength(1));
    });

    testWidgets('an archived note offers unarchive', (tester) async {
      var haptics = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics++;
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Shelved', content: noteContent());
      final note = controller.notes.single;
      await controller.mutations.archiveWrites.archive(note.id);
      final archived = controller.archivedNotes.single;

      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(existing: archived, controller: controller)),
      );

      await tester.tap(find.byIcon(Icons.unarchive_outlined));
      await tester.pumpAndSettle();

      expect(controller.notes.single.id, note.id);
      expect(controller.archivedNotes, isEmpty);
      expect(haptics, 1);
    });

    testWidgets('delete in the pane reports through onClosed, not a pop',
        (tester) async {
      final controller = NotesController(MockRepository());
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Pane delete',
        content: noteContent(),
      );
      final existing = controller.notes.first;
      final results = <NoteDetailResult>[];

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(
            existing: existing,
            controller: controller,
            onClosed: results.add,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(results, hasLength(1));
      expect(results.single.deleted, isTrue);
      expect(controller.trash, hasLength(1));
    });

    testWidgets('delete pops only after awaited delete success',
        (tester) async {
      final delayedRepo = DelayedRepository();
      final delayedController = NotesController(delayedRepo);

      await delayedController.load();
      delayedRepo.upsertCompleter.complete();
      await delayedController.mutations.addOrUpdate(
        title: 'Delayed Delete',
        content: noteContent(),
      );
      final existing = delayedController.notes.first;

      delayedRepo.deferUpsertOnDelete = true;

      await tester.pumpWidget(
        buildTestApp(
            NoteDetailPage(existing: existing, controller: delayedController)),
      );

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pump();

      expect(find.byType(NoteDetailPage), findsOneWidget);

      delayedRepo.deleteCompleter.complete();
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
    });

    testWidgets('toolbar offers H1-H3 and a code block button', (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      await tester.pump();

      final dropdown =
          tester.widget<QuillToolbarSelectHeaderStyleDropdownButton>(
        find.byType(QuillToolbarSelectHeaderStyleDropdownButton),
      );
      expect(
        dropdown.options.attributes,
        [Attribute.header, Attribute.h1, Attribute.h2, Attribute.h3],
      );

      final codeBlockButtons = tester
          .widgetList<QuillToolbarToggleStyleButton>(
            find.byType(QuillToolbarToggleStyleButton),
          )
          .where((button) => button.attribute == Attribute.codeBlock);
      expect(codeBlockButtons, hasLength(1));
    });

    testWidgets('code blocks use a monospace style', (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      await tester.pump();

      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      expect(editor.config.customStyles?.code?.style.fontFamily, 'monospace');
    });

    testWidgets('headings and code blocks survive a save', (tester) async {
      final note = makeNote(
        id: 'rich',
        title: 'Rich',
        content: headingAndCodeContent(),
      );
      mockRepo.notes.add(note);

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(
            existing: note,
            controller: controller,
            showToolbar: false,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      final saved = mockRepo.notes.single;
      final decoded = jsonDecode(saved.content);
      final ops = ((decoded is Map ? decoded['ops'] : decoded) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(ops.first['attributes'], {'header': 1});
      expect(ops[1]['attributes'], {'code-block': true});
      expect(saved.plainText, 'Title\nCode\n');
    });

    testWidgets('toolbar stays usable at 320 px and 200% text in dark mode',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final note = makeNote(
        id: 'narrow',
        title: 'Narrow',
        content: headingAndCodeContent(),
      );

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(existing: note, controller: controller),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pump();

      expect(tester.getSize(find.byType(NoteDetailPage)).width, 320);
      expect(
        MediaQuery.textScalerOf(tester.element(find.byType(NoteDetailPage)))
            .scale(10),
        20,
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byType(QuillToolbarSelectHeaderStyleDropdownButton),
        findsOneWidget,
      );
      expect(find.byType(QuillEditor), findsOneWidget);

      final codeBlockButton = find.byWidgetPredicate(
        (widget) =>
            widget is QuillToolbarToggleStyleButton &&
            widget.attribute == Attribute.codeBlock,
      );
      expect(codeBlockButton, findsOneWidget);
      for (final action in [
        find.byType(QuillToolbarSelectHeaderStyleDropdownButton),
        codeBlockButton,
      ]) {
        final rect = tester.getRect(action);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }

      // Pop the page so the editor and its caret blink timer are disposed.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
    });

    testWidgets('unparseable note opens a read-only broken state',
        (tester) async {
      const raw = '{"ops":[{"insert":"truncated';
      final broken = makeNote(id: 'broken', title: 'Garbled', content: raw);
      mockRepo.notes.add(broken);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(existing: broken, controller: controller),
        ),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      expect(find.text(l10n.brokenNoteTitle), findsOneWidget);
      expect(find.text(raw), findsOneWidget);
      expect(find.byIcon(Icons.save), findsNothing);
      expect(find.byIcon(Icons.text_format), findsNothing);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(mockRepo.notes.single.content, raw);
    });

    testWidgets('broken state can copy the raw content', (tester) async {
      const raw = 'not a delta at all';
      final broken = makeNote(id: 'broken', title: 'Garbled', content: raw);
      mockRepo.notes.add(broken);
      await controller.load();

      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          calls.add(call);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(existing: broken, controller: controller),
        ),
      );

      await tester.tap(find.byIcon(Icons.copy));
      await tester.pump();

      final copyCall = calls.firstWhere(
        (call) => call.method == 'Clipboard.setData',
      );
      expect((copyCall.arguments as Map)['text'], raw);
      expect(mockRepo.notes.single.content, raw);
    });
    testWidgets('image button is hidden when image storage is not ready',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      await tester.pump();

      expect(find.byIcon(Icons.image_outlined), findsNothing);

      // Pop the page so the editor's caret timer is disposed.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
    });

    testWidgets('image button offers camera and gallery', (tester) async {
      final root = Directory.systemTemp.createTempSync('fox_ui_images');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      final store = ImageStore(rootPath: root.path);
      final imageController =
          NotesController(MockRepository(), imageStore: store);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: imageController)),
      );
      await tester.pump();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byIcon(Icons.image_outlined));
      await tester.pumpAndSettle();

      expect(find.text(l10n.takePhoto), findsOneWidget);
      expect(find.text(l10n.chooseFromGallery), findsOneWidget);

      // Close the menu without picking a source, then leave the page so the
      // editor's caret timer is disposed.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
    });

    testWidgets('a gallery pick requests no photo permission', (tester) async {
      final root = Directory.systemTemp.createTempSync('fox_ui_pick');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      final store = ImageStore(rootPath: root.path);
      final imageController =
          NotesController(MockRepository(), imageStore: store);
      final picker = RecordingImagePicker();

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(controller: imageController, imagePicker: picker),
        ),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byIcon(Icons.image_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.chooseFromGallery));
      await tester.pumpAndSettle();

      expect(picker.lastSource, ImageSource.gallery);
      expect(picker.lastRequestFullMetadata, isFalse);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
    });

    testWidgets('an image-only note is not treated as empty on back',
        (tester) async {
      final root = Directory.systemTemp.createTempSync('fox_ui_image_note');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      final store = ImageStore(rootPath: root.path);
      final repo = CountingRepository();
      final imageController = NotesController(repo, imageStore: store);
      final note = makeNote(
        id: 'image-only',
        content: contentOf(
          Document.fromJson([
            {
              'insert': {'image': 'attachments/a.jpg'},
            },
            {'insert': '\n'},
          ]),
        ).deltaJson,
      );
      await repo.upsert(note);

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(existing: note, controller: imageController),
        ),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(find.text(l10n.noteCannotBeEmpty), findsNothing);
      expect(repo.notes.single.embeddedImagePaths, ['attachments/a.jpg']);
    });

    testWidgets('renders a placeholder when an image cannot be resolved',
        (tester) async {
      final imageController = NotesController(MockRepository());
      final note = makeNote(
        id: 'with-image',
        title: 'Has image',
        content: contentOf(
          Document.fromJson([
            {'insert': 'text\n'},
            {
              'insert': {'image': 'attachments/missing.jpg'},
            },
            {'insert': '\n'},
          ]),
        ).deltaJson,
      );

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(
            existing: note,
            controller: imageController,
            showToolbar: false,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      expect(find.text(l10n.imageUnavailable), findsOneWidget);
    });

    testWidgets('tapping a link in the body opens it through the launcher',
        (tester) async {
      final launched = <Uri>[];
      final note = makeNote(
        id: 'tap-link',
        title: 'Link',
        content: contentOf(
          Document.fromJson([
            {
              'insert': 'Fox site',
              'attributes': {'link': 'https://fox.example'},
            },
            {'insert': '\n'},
          ]),
        ).deltaJson,
      );
      mockRepo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(
            existing: note,
            controller: controller,
            linkLauncher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pump();

      final rich = find.descendant(
        of: find.byType(QuillEditor),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text.toPlainText().contains('Fox site'),
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(rich);
      final caret = paragraph.getOffsetForCaret(
        const TextPosition(offset: 2),
        Rect.zero,
      );
      await tester.tapAt(
        paragraph.localToGlobal(
          caret + Offset(1, paragraph.size.height / 2),
        ),
      );
      await tester.pump();

      expect(launched, hasLength(1));
      expect(launched.single.toString(), 'https://fox.example');

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
    });

    testWidgets('a scheme-less host is accepted and saved as https',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Fox site',
        const TextSelection.collapsed(offset: 8),
      );
      editor.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 8),
        ChangeSource.local,
      );

      await tester.tap(find.byIcon(Icons.link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(find.byType(TextFormField), 'fox.example');
      await tester.tap(find.text(l10n.linkApply));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(l10n.invalidUrl), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Scheme-less');
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      final stored = jsonDecode(mockRepo.notes.single.content) as List;
      expect(
        stored.any(
          (op) =>
              op is Map &&
              (op['attributes'] as Map?)?['link'] == 'https://fox.example',
        ),
        isTrue,
      );
    });

    testWidgets('editing a link over mixed styles keeps the whole run',
        (tester) async {
      final note = makeNote(
        id: 'mixed-link',
        title: 'Mixed',
        content: contentOf(
          Document.fromJson([
            {
              'insert': 'Fox ',
              'attributes': {'link': 'https://fox.example'},
            },
            {
              'insert': 'site',
              'attributes': {'link': 'https://fox.example', 'bold': true},
            },
            {'insert': '\n'},
          ]),
        ).deltaJson,
      );
      mockRepo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        ChangeSource.local,
      );

      await tester.tap(find.byIcon(Icons.link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.byType(TextFormField),
        'https://moved.example',
      );
      await tester.tap(find.text(l10n.linkApply));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(editor.controller.document.toPlainText(), 'Fox site\n');
      expect(
        editor.controller.document
            .toDelta()
            .toJson()
            .where((op) {
              final attributes = op['attributes'] as Map?;
              return attributes?['link'] == 'https://moved.example';
            })
            .map((op) => op['insert'])
            .join(),
        'Fox site',
      );
    });
  });

  group('NoteDetailPage - Autosave', () {
    testWidgets('autosave persists a new note after the debounce', (
      tester,
    ) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.enterText(find.byType(TextField).first, 'Debounced');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(repo.upsertCount, 1);
      expect(repo.notes, hasLength(1));
      expect(repo.notes.single.title, 'Debounced');
      expect(find.byTooltip(l10n.saved), findsOneWidget);
    });

    testWidgets('autosave fires once per debounce window', (tester) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, 'A');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(titleField, 'AB');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(titleField, 'ABC');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(repo.upsertCount, 1);
      expect(repo.notes.single.title, 'ABC');
    });

    testWidgets('pausing the app flushes the open note', (tester) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, 'Lifecycle Draft');
      await tester.pump(const Duration(milliseconds: 100));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();

      expect(repo.upsertCount, 1);
      expect(repo.notes.single.title, 'Lifecycle Draft');
    });

    testWidgets('autosaved note is restored by a fresh controller', (
      tester,
    ) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, 'Crash Draft');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      final relaunched = NotesController(repo);
      await relaunched.load();

      expect(relaunched.notes, hasLength(1));
      expect(relaunched.notes.single.title, 'Crash Draft');
    });

    testWidgets('autosave plus save button does not duplicate the note', (
      tester,
    ) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      await tester.enterText(find.byType(TextField).first, 'Single Note');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(repo.notes, hasLength(1));

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(repo.notes, hasLength(1));
      expect(repo.notes.single.title, 'Single Note');
    });

    testWidgets('discarding an emptied autosaved note removes the stored row', (
      tester,
    ) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, 'Temp');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(repo.notes, hasLength(1));

      await tester.enterText(titleField, '');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(repo.notes, isEmpty);

      final reloaded = NotesController(repo);
      await reloaded.load();
      expect(reloaded.notes, isEmpty);
    });

    testWidgets('keystrokes during an in-flight write are still saved', (
      tester,
    ) async {
      final repo = GatedRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, 'First');
      await tester.pump(const Duration(milliseconds: 700));
      expect(repo.writes, hasLength(1));

      await tester.enterText(titleField, 'Second');
      await tester.pump(const Duration(milliseconds: 700));

      repo.writes[0].complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(repo.writes, hasLength(2));

      repo.writes[1].complete();
      await tester.pumpAndSettle();

      expect(repo.notes.single.title, 'Second');
    });

    testWidgets('ticking a checklist box marks the note dirty and autosaves', (
      tester,
    ) async {
      const content = '{"ops":['
          '{"insert":"Milk"},'
          r'{"insert":"\n","attributes":{"list":"checked"}},'
          '{"insert":"Eggs"},'
          r'{"insert":"\n","attributes":{"list":"unchecked"}}'
          ']}';
      final repo = CountingRepository();
      repo.notes.add(
        makeNote(id: 'checklist', title: 'Shopping', content: content),
      );
      final controller = NotesController(repo);
      await controller.load();
      final existing = controller.find('checklist')!;

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(existing: existing, controller: controller),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final boxes = tester
          .widgetList<QuillCheckboxPoint>(find.byType(QuillCheckboxPoint));
      final unchecked = boxes.toList().indexWhere((box) => !box.value);
      expect(unchecked, greaterThanOrEqualTo(0));

      // A checkbox tap only changes attributes, never the plain text.
      await tester.tap(find.byType(QuillCheckboxPoint).at(unchecked));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(repo.upsertCount, 1);
      expect(repo.notes.single.checklistProgress, (done: 2, total: 2));
    });

    testWidgets('moving the caret does not mark the note dirty', (
      tester,
    ) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(controller: controller, showToolbar: false),
        ),
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );

      await tester.enterText(find.byType(TextField).first, 'Stable');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(repo.upsertCount, 1);
      expect(find.byTooltip(l10n.saved), findsOneWidget);

      // Selection changes notify the controller but are not text edits.
      final quill =
          tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;
      quill.updateSelection(
        const TextSelection.collapsed(offset: 0),
        ChangeSource.local,
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(repo.upsertCount, 1);
      expect(find.byTooltip(l10n.saved), findsOneWidget);
    });

    testWidgets('delete cancels a pending autosave', (tester) async {
      final repo = CountingRepository();
      final controller = NotesController(repo);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Doomed', content: noteContent());
      final existing = controller.notes.first;

      await tester.pumpWidget(
        buildTestApp(
          NoteDetailPage(existing: existing, controller: controller),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'Doomed edited');
      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(controller.notes, isEmpty);
      expect(repo.notes.single.deletedAt, isNotNull);
    });

    testWidgets('discard waits for an in-flight write before removing', (
      tester,
    ) async {
      final repo = GatedUpsertRepository();
      final controller = NotesController(repo);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );

      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, 'Draft');
      await tester.pump(const Duration(milliseconds: 700));
      expect(repo.upsertCompleter.isCompleted, isFalse);

      await tester.enterText(titleField, '');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(repo.notes, isEmpty);

      repo.upsertCompleter.complete();
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsNothing);
      expect(repo.notes, isEmpty);
    });
  });
}
