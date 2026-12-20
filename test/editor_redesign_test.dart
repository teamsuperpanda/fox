import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/home_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/notes_controller.dart';

import 'test_helpers.dart';

void main() {
  late MockRepository repo;
  late NotesController controller;

  setUp(() {
    repo = MockRepository();
    controller = NotesController(repo);
  });

  group('editor app bar overflow', () {
    testWidgets('narrow phone moves metadata actions into one menu',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final note = makeNote(id: 'narrow', title: 'Narrow');
      await controller.load();
      repo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byTooltip('More actions'), findsOneWidget);
      expect(find.byTooltip('Pin'), findsOneWidget);
      expect(find.byTooltip('Folder'), findsNothing);
      expect(find.byTooltip('Tags'), findsNothing);
      expect(find.byTooltip('Note Colour'), findsNothing);
      expect(find.byTooltip('Share note'), findsNothing);

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailPage)),
      );
      expect(find.text(l10n.folder), findsOneWidget);
      expect(find.text(l10n.tags), findsOneWidget);
      expect(find.text(l10n.noteColour), findsOneWidget);
      expect(find.text(l10n.hideFormattingToolbar), findsOneWidget);
      expect(find.text(l10n.shareNote), findsOneWidget);

      await tester.tap(find.text(l10n.folder));
      await tester.pumpAndSettle();
      expect(find.text(l10n.moveToFolder), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await _disposeEditor(tester);
    });

    testWidgets('wide layout keeps the full icon row', (tester) async {
      final note = makeNote(id: 'wide', title: 'Wide');
      repo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );
      await tester.pump();

      expect(find.byTooltip('Folder'), findsOneWidget);
      expect(find.byTooltip('Tags'), findsOneWidget);
      expect(find.byTooltip('Note Colour'), findsOneWidget);
      expect(find.byTooltip('Share note'), findsOneWidget);
      expect(find.byTooltip('More actions'), findsNothing);
      await _disposeEditor(tester);
    });
  });

  group('single save FAB', () {
    testWidgets('new note has a direct save FAB with no menu', (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      await tester.pump();

      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('Save note'), findsOneWidget);
      expect(find.byIcon(Icons.save), findsOneWidget);
      expect(find.byTooltip('Note actions'), findsNothing);
      expect(find.byIcon(Icons.delete), findsNothing);
      expect(find.byIcon(Icons.archive_outlined), findsNothing);
      await _disposeEditor(tester);
    });

    testWidgets('existing note saves directly too and has no archive or delete',
        (tester) async {
      final note = makeNote(id: 'note', title: 'Existing');
      repo.notes.add(note);
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(existing: note, controller: controller)),
      );
      await tester.pump();

      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('Save note'), findsOneWidget);
      expect(find.byIcon(Icons.save), findsOneWidget);
      expect(find.byTooltip('Note actions'), findsNothing);
      expect(find.byIcon(Icons.delete), findsNothing);
      expect(find.byIcon(Icons.archive_outlined), findsNothing);

      await tester.tap(find.byTooltip('Save note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsNothing);
      await _disposeEditor(tester);
    });

    testWidgets('two-pane detail pane keeps the full action row at 360 dp',
        (tester) async {
      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final twoPaneController = NotesController(MockRepository());
      await twoPaneController.load();
      await twoPaneController.mutations.addOrUpdate(
        title: 'Pane note',
        content: noteContent('Pane body'),
      );
      await twoPaneController.setFabAnimation(false);

      await tester.pumpWidget(
        buildTestApp(HomePage(controller: twoPaneController)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pane note').first);
      await tester.pumpAndSettle();

      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(find.byTooltip('More actions'), findsNothing);
      expect(find.byTooltip('Folder'), findsOneWidget);
      expect(find.byTooltip('Tags'), findsOneWidget);
      expect(find.byTooltip('Share note'), findsOneWidget);
      await _disposeEditor(tester);
    });
  });

  group('title bell alignment', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('bell centres on a single-line title at ${scale}x',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final note = makeNote(id: 'one', title: 'Single line');
        repo.notes.add(note);
        await controller.load();

        await tester.pumpWidget(
          buildTestApp(NoteDetailPage(existing: note, controller: controller)),
        );
        await tester.pump();

        final title = find.byType(TextField).first;
        final bell = find.byTooltip('Set reminder');
        final titleRect = tester.getRect(title);
        final bellRect = tester.getRect(bell);
        expect((titleRect.center.dy - bellRect.center.dy).abs(),
            lessThanOrEqualTo(1.5));
        expect(bellRect.width, greaterThanOrEqualTo(48));
        expect(bellRect.height, greaterThanOrEqualTo(48));
        await _disposeEditor(tester);
      });

      testWidgets(
          'long title stays single line with the bell centred at ${scale}x',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final note = makeNote(
            id: 'many', title: List.generate(60, (_) => 'A').join(' '));
        repo.notes.add(note);
        await controller.load();

        await tester.pumpWidget(
          buildTestApp(NoteDetailPage(existing: note, controller: controller)),
        );
        await tester.pump();

        final title = find.byType(TextField).first;
        final bell = find.byTooltip('Set reminder');
        final titleRect = tester.getRect(title);
        final bellRect = tester.getRect(bell);
        final style = Theme.of(tester.element(title)).textTheme.headlineSmall;
        final lineHeight =
            scale * (style?.fontSize ?? 24) * (style?.height ?? 1.2);
        expect(titleRect.height, lessThan(lineHeight * 1.5));
        expect((titleRect.center.dy - bellRect.center.dy).abs(),
            lessThanOrEqualTo(1.5));
        await _disposeEditor(tester);
      });
    }
  });

  group('toolbar touch targets', () {
    testWidgets('controls are at least 48dp at 360px and 2x text',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final bold = find.ancestor(
        of: find.byIcon(Icons.format_bold),
        matching: find.byType(IconButton),
      );
      final boldSize = tester.getSize(bold);
      expect(boldSize.width, greaterThanOrEqualTo(48));
      expect(boldSize.height, greaterThanOrEqualTo(48));

      final link = find.ancestor(
        of: find.byIcon(Icons.link),
        matching: find.byType(IconButton),
      );
      final linkSize = tester.getSize(link);
      expect(linkSize.width, greaterThanOrEqualTo(48));
      expect(linkSize.height, greaterThanOrEqualTo(48));

      final more = find.ancestor(
        of: find.byIcon(Icons.more_vert),
        matching: find.byWidgetPredicate((widget) => widget is PopupMenuButton),
      );
      final moreSize = tester.getSize(more);
      expect(moreSize.width, greaterThanOrEqualTo(48));
      expect(moreSize.height, greaterThanOrEqualTo(48));
      await _disposeEditor(tester);
    });
  });

  group('More formatting menu', () {
    testWidgets('applies quote and clears formatting', (tester) async {
      await tester.pumpWidget(
        buildTestApp(NoteDetailPage(controller: controller)),
      );
      await tester.pump();

      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Quoted line',
        const TextSelection.collapsed(offset: 11),
      );
      editor.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 11),
        ChangeSource.local,
      );
      await tester.pump();

      await tester.tap(find.byTooltip('More formatting'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quote'));
      await tester.pumpAndSettle();

      var ops = _deltaOps(editor.controller);
      expect(
        ops.any((op) => (op['attributes'] as Map?)?['blockquote'] == true),
        isTrue,
      );

      await tester.tap(find.byTooltip('More formatting'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear format'));
      await tester.pumpAndSettle();

      ops = _deltaOps(editor.controller);
      expect(
        ops.any((op) => (op['attributes'] as Map?)?['blockquote'] == true),
        isFalse,
      );
      await _disposeEditor(tester);
    });
  });
}

List<Map<String, dynamic>> _deltaOps(QuillController controller) {
  final json =
      const NoteContentCodec().fromDocument(controller.document).deltaJson;
  return (jsonDecode(json) as List).cast<Map<String, dynamic>>();
}

Future<void> _disposeEditor(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 500));
}
