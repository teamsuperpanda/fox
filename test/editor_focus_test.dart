import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/notes_controller.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('body keeps focus across autosave and page rebuilds',
      (tester) async {
    final repo = MockRepository();
    final controller = NotesController(repo);
    await controller.load();
    await tester.pumpWidget(
      buildTestApp(NoteDetailPage(controller: controller)),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, 'test');
    await tester.pump();

    final titleNode = tester
        .widget<EditableText>(
          find.descendant(
            of: find.byType(TextField).first,
            matching: find.byType(EditableText),
          ),
        )
        .focusNode;
    expect(titleNode.hasFocus, isTrue);

    final rect = tester.getRect(find.byType(QuillEditor));
    await tester.tapAt(rect.topLeft + const Offset(80, 30));
    await tester.pump();
    expect(titleNode.hasFocus, isFalse);

    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    editor.controller.replaceText(
      0,
      0,
      'Hello',
      const TextSelection.collapsed(offset: 5),
    );
    await tester.pump();
    expect(titleNode.hasFocus, isFalse);

    // Autosave happens silently with no saved indicator in the app bar.
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    expect(find.byTooltip('Saved'), findsNothing);
    expect(titleNode.hasFocus, isFalse);

    // A session rebuild from another action must not steal body focus either.
    await tester.tap(find.byTooltip('Pin'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(titleNode.hasFocus, isFalse);
    expect(
      tester.widget<QuillEditor>(find.byType(QuillEditor)).focusNode.hasFocus,
      isTrue,
    );
  });
}
