import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/startup.dart';
import 'package:fox/widgets/note_list.dart';

import 'test_helpers.dart';

const _phoneLandscape = Size(844, 390);
const _tabletPortrait = Size(1024, 1366);
const _tabletLandscape = Size(1366, 1024);
const _narrowPhone = Size(400, 800);

void _setScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<NotesController> _controllerWithNote() async {
  final controller = NotesController(MockRepository());
  await controller.load();
  await controller.mutations.addOrUpdate(
    title: 'Tablet note',
    content: noteContent('Tablet note'),
  );
  await controller.setFabAnimation(false);
  return controller;
}

Widget _home(NotesController controller) => HomePage(controller: controller);

Finder _listTitle(String title) => find.descendant(
      of: find.byType(NoteList),
      matching: find.text(title),
    );

void main() {
  group('home layout breakpoint', () {
    testWidgets('phone in landscape stays single pane without overflow',
        (tester) async {
      _setScreen(tester, _phoneLandscape);
      final controller = await _controllerWithNote();

      await tester.pumpWidget(buildTestApp(_home(controller)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NoteList), findsOneWidget);
      expect(find.byType(NoteDetailPage), findsNothing);
      expect(find.text('Select a note to edit'), findsNothing);
    });

    testWidgets('just below the breakpoint stays single pane', (tester) async {
      _setScreen(tester, const Size(599, 900));
      final controller = await _controllerWithNote();

      await tester.pumpWidget(buildTestApp(_home(controller)));
      await tester.pumpAndSettle();

      expect(find.text('Select a note to edit'), findsNothing);
      await tester.tap(_listTitle('Tablet note').first);
      await tester.pumpAndSettle();

      // Selecting a note pushes the full editor instead of using a pane.
      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
    });

    for (final size in [_tabletPortrait, _tabletLandscape]) {
      testWidgets('two panes at ${size.width}x${size.height}', (tester) async {
        _setScreen(tester, size);
        final controller = await _controllerWithNote();

        await tester.pumpWidget(buildTestApp(_home(controller)));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Select a note to edit'), findsOneWidget);

        await tester.tap(_listTitle('Tablet note').first);
        await tester.pumpAndSettle();

        // The editor sits beside the list, not on a pushed route.
        expect(find.byType(NoteDetailPage), findsOneWidget);
        expect(find.byType(NoteList), findsOneWidget);
        expect(find.byType(HomePage), findsOneWidget);
        expect(tester.takeException(), isNull);

        final listRight = tester.getRect(find.byType(NoteList)).right;
        final editorLeft = tester.getRect(find.byType(NoteDetailPage)).left;
        expect(editorLeft, greaterThanOrEqualTo(listRight));
      });
    }

    testWidgets(
        'the selected pane note survives a resize across the breakpoint',
        (tester) async {
      _setScreen(tester, _tabletLandscape);
      final controller = await _controllerWithNote();

      await tester.pumpWidget(buildTestApp(_home(controller)));
      await tester.pumpAndSettle();
      await tester.tap(_listTitle('Tablet note').first);
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsOneWidget);

      tester.view.physicalSize = _narrowPhone;
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsNothing);
      expect(_listTitle('Tablet note'), findsWidgets);

      tester.view.physicalSize = _tabletLandscape;
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NoteDetailPage),
          matching: find.text('Tablet note'),
        ),
        findsWidgets,
      );
    });
  });

  group('supported orientations', () {
    test('a phone allows landscape but not upside down', () {
      expect(
        supportedOrientationsFor(_phoneLandscape),
        [
          DeviceOrientation.portraitUp,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
      );
    });

    test('a tablet allows every orientation', () {
      expect(
        supportedOrientationsFor(_tabletPortrait),
        DeviceOrientation.values,
      );
    });

    test('the split is the two pane breakpoint', () {
      expect(
        supportedOrientationsFor(
          Size(AppConstants.twoPaneBreakWidth - 1, 900),
        ),
        isNot(DeviceOrientation.values),
      );
      expect(
        supportedOrientationsFor(Size(AppConstants.twoPaneBreakWidth, 900)),
        DeviceOrientation.values,
      );
    });
  });
}
