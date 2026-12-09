import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/widgets/note_folder_picker_dialog.dart';
import 'test_helpers.dart';

void main() {
  final createdAt = DateTime(2026);
  final parent = Folder(id: 'parent', name: 'Inbox', createdAt: createdAt);
  final child = Folder(
    id: 'child',
    name: 'Inbox',
    createdAt: createdAt,
    parentId: parent.id,
  );

  testWidgets('nested folders with the same name show their path',
      (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        NoteFolderPickerDialog(
          folders: [parent, child],
          selectedFolderId: null,
          onSelected: (_) {},
        ),
      ),
    );

    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Inbox / Inbox'), findsOneWidget);
  });

  testWidgets('a supplied label wins over the default path', (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        NoteFolderPickerDialog(
          folders: [parent, child],
          selectedFolderId: null,
          folderLabel: (folder) => 'label:${folder.id}',
          onSelected: (_) {},
        ),
      ),
    );

    expect(find.text('label:parent'), findsOneWidget);
    expect(find.text('label:child'), findsOneWidget);
  });

  testWidgets('picking a folder reports its id and closes', (tester) async {
    String? pickedId = 'unset';

    await tester.pumpWidget(
      buildTestApp(
        NoteFolderPickerDialog(
          folders: [parent],
          selectedFolderId: null,
          onSelected: (id) => pickedId = id,
        ),
      ),
    );

    await tester.tap(find.text('Inbox'));
    await tester.pumpAndSettle();

    expect(pickedId, parent.id);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
