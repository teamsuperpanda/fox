import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/models/note.dart';

/// The stored content string for an editor document.
String _contentOf(Document document) =>
    const NoteContentCodec().fromDocument(document).deltaJson;

const NoteContentCodec _codec = NoteContentCodec();

void main() {
  group('Note Model', () {
    late DateTime testDateTime;
    late Note note;

    setUp(() {
      testDateTime = DateTime(2025, 11, 14, 10, 30);
      note = Note(
        id: 'test-id-123',
        title: 'Test Note',
        content: r'{"ops":[{"insert":"Hello World\n"}]}',
        pinned: false,
        updatedAt: testDateTime,
      );
    });

    test('creates a note with all fields', () {
      expect(note.id, equals('test-id-123'));
      expect(note.title, equals('Test Note'));
      expect(note.content, equals(r'{"ops":[{"insert":"Hello World\n"}]}'));
      expect(note.pinned, equals(false));
      expect(note.updatedAt, equals(testDateTime));
      expect(note.tags, isEmpty);
    });

    test('copyWith creates new note with updated fields', () {
      final updated = note.copyWith(
        title: 'Updated Title',
        pinned: true,
        tags: ['tag1'],
      );

      expect(updated.id, equals(note.id));
      expect(updated.title, equals('Updated Title'));
      expect(updated.pinned, equals(true));
      expect(updated.content, equals(note.content));
      expect(updated.updatedAt, equals(note.updatedAt));
      expect(updated.tags, equals(['tag1']));
    });

    test('copyWith preserves unchanged fields', () {
      final updated = note.copyWith(title: 'New Title');

      expect(updated.id, equals(note.id));
      expect(updated.content, equals(note.content));
      expect(updated.updatedAt, equals(note.updatedAt));
    });

    test('copyWith with all null values returns identical note', () {
      final updated = note.copyWith();

      expect(updated.id, equals(note.id));
      expect(updated.title, equals(note.title));
      expect(updated.content, equals(note.content));
      expect(updated.pinned, equals(note.pinned));
      expect(updated.updatedAt, equals(note.updatedAt));
    });

    test('toMap converts note to map', () {
      final map = note.toMap();

      expect(map['id'], equals('test-id-123'));
      expect(map['title'], equals('Test Note'));
      expect(map['content'], equals(r'{"ops":[{"insert":"Hello World\n"}]}'));
      expect(map['pinned'], equals(0)); // false -> 0
      expect(map['updatedAt'], equals(testDateTime.millisecondsSinceEpoch));
      expect(map['tags'], equals([]));
    });

    test('toMap converts pinned true to 1', () {
      final pinnedNote = note.copyWith(pinned: true);
      final map = pinnedNote.toMap();

      expect(map['pinned'], equals(1));
    });

    test('fromMap creates note from map', () {
      final map = {
        'id': 'map-id',
        'title': 'From Map',
        'content': r'{"ops":[{"insert":"Content\n"}]}',
        'pinned': 1, // 1 -> true
        'updatedAt': testDateTime.millisecondsSinceEpoch,
        'tags': ['a', 'b'],
      };

      final created = Note.fromMap(map);

      expect(created.id, equals('map-id'));
      expect(created.title, equals('From Map'));
      expect(created.content, equals(r'{"ops":[{"insert":"Content\n"}]}'));
      expect(created.pinned, equals(true));
      expect(created.updatedAt, equals(testDateTime));
      expect(created.tags, equals(['a', 'b']));
    });

    test('fromMap converts 0 to pinned false', () {
      final map = {
        'id': 'id',
        'title': 'title',
        'content': '{}',
        'pinned': 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      };

      final created = Note.fromMap(map);
      expect(created.pinned, equals(false));
    });

    test('fromMap handles missing optional fields with defaults', () {
      final map = {
        'id': 'id',
        'updatedAt': testDateTime.millisecondsSinceEpoch,
      };

      final created = Note.fromMap(map);

      expect(created.id, equals('id'));
      expect(created.title, equals(''));
      expect(created.content, equals(''));
      expect(created.pinned, equals(false));
      expect(created.updatedAt, equals(testDateTime));
    });

    test('toMap and fromMap round-trip preserves data', () {
      final map = note.toMap();
      final recreated = Note.fromMap(map);

      expect(recreated.id, equals(note.id));
      expect(recreated.title, equals(note.title));
      expect(recreated.content, equals(note.content));
      expect(recreated.pinned, equals(note.pinned));
      expect(recreated.updatedAt, equals(note.updatedAt));
    });

    test('plainText extracts text from document', () {
      final plainText = note.plainText;
      expect(plainText, isA<String>());
    });

    test('plainText from empty content returns empty string', () {
      final emptyNote = note.copyWith(content: '');
      final plainText = emptyNote.plainText;

      // Empty document returns newline by default in flutter_quill
      expect(plainText.trim(), equals(''));
    });

    test('plainText keeps headings and code blocks as readable text', () {
      final doc = Document.fromJson([
        {
          'insert': 'Groceries\n',
          'attributes': {'header': 1}
        },
        {'insert': 'Milk, eggs\n'},
        {
          'insert': 'print(1)\n',
          'attributes': {'code-block': true}
        },
        {
          'insert': 'print(2)\n',
          'attributes': {'code-block': true}
        },
      ]);
      final headingNote = note.copyWith(content: _contentOf(doc));

      // Headings lose their marker, code block lines keep their own newlines.
      expect(
        headingNote.plainText,
        'Groceries\nMilk, eggs\nprint(1)\nprint(2)\n',
      );
      expect(headingNote.plainText.contains('#'), isFalse);
    });

    test('plainText keeps each heading level as plain text', () {
      final doc = Document.fromJson([
        {
          'insert': 'One\n',
          'attributes': {'header': 1}
        },
        {
          'insert': 'Two\n',
          'attributes': {'header': 2}
        },
        {
          'insert': 'Three\n',
          'attributes': {'header': 3}
        },
      ]);
      final headingNote = note.copyWith(content: _contentOf(doc));

      expect(headingNote.plainText, 'One\nTwo\nThree\n');
    });

    test('documentToContent creates valid JSON string', () {
      final doc = Document();
      final content = _contentOf(doc);

      expect(content, isA<String>());
      // Should be valid JSON that can be decoded
      expect(() => jsonDecode(content), returnsNormally);
    });

    // --- copyWith sentinels ---

    test('copyWith folderId null clears folderId', () {
      final n = note.copyWith(folderId: 'f1');
      expect(n.folderId, 'f1');

      final cleared = n.copyWith(folderId: null);
      expect(cleared.folderId, isNull);
    });

    test('copyWith color null clears color', () {
      final n = note.copyWith(color: '#FF0000');
      expect(n.color, '#FF0000');

      final cleared = n.copyWith(color: null);
      expect(cleared.color, isNull);
    });

    test('copyWith preserves folderId and color when not cleared', () {
      final n = note.copyWith(folderId: 'f2', color: '#00FF00');
      final copy = n.copyWith(title: 'New');
      expect(copy.folderId, 'f2');
      expect(copy.color, '#00FF00');
    });

    test('copyWith archivedAt sets and clears the archive timestamp', () {
      final archivedAt = DateTime(2025, 4, 1, 9);
      final archived = note.copyWith(archivedAt: archivedAt);
      expect(archived.archivedAt, archivedAt);
      expect(archived.isArchived, isTrue);

      final restored = archived.copyWith(archivedAt: null);
      expect(restored.archivedAt, isNull);
      expect(restored.isArchived, isFalse);
      expect(restored.copyWith().archivedAt, isNull);
    });

    // --- fromMap/toMap with all fields ---

    test('toMap and fromMap round-trip with all optional fields', () {
      final full = Note(
        id: 'full-id',
        title: 'Full',
        content: r'{"ops":[{"insert":"hi\n"}]}',
        pinned: true,
        updatedAt: testDateTime,
        tags: ['x', 'y'],
        folderId: 'folder-42',
        color: '#AB47BC',
        archivedAt: testDateTime,
      );
      final map = full.toMap();
      expect(map['folderId'], 'folder-42');
      expect(map['color'], '#AB47BC');
      expect(map['tags'], ['x', 'y']);
      expect(map['archivedAt'], testDateTime.millisecondsSinceEpoch);

      final restored = Note.fromMap(map);
      expect(restored.folderId, 'folder-42');
      expect(restored.color, '#AB47BC');
      expect(restored.tags, ['x', 'y']);
      expect(restored.pinned, isTrue);
      expect(restored.archivedAt, testDateTime);
    });

    test('fromMap handles null folderId and color', () {
      final map = {
        'id': 'id',
        'title': 'T',
        'content': '',
        'pinned': 0,
        'updatedAt': testDateTime.millisecondsSinceEpoch,
      };
      final n = Note.fromMap(map);
      expect(n.folderId, isNull);
      expect(n.color, isNull);
      expect(n.archivedAt, isNull);
    });

    // --- document with ops wrapped in Map ---

    test('plainText handles content with ops key', () {
      final n = note.copyWith(
        content: r'{"ops":[{"insert":"wrapped\n"}]}',
      );
      expect(n.plainText, contains('wrapped'));
    });

    test('plainText is empty for an empty ops list', () {
      final n = note.copyWith(content: '{"ops":[]}');
      expect(n.plainText, '');
    });

    test('checklist progress counts checked and unchecked lines', () {
      final n = note.copyWith(
        content: '{"ops":['
            '{"insert":"Milk"},'
            r'{"insert":"\n","attributes":{"list":"checked"}},'
            '{"insert":"Eggs"},'
            r'{"insert":"\n","attributes":{"list":"unchecked"}},'
            '{"insert":"Bread"},'
            r'{"insert":"\n","attributes":{"list":"bullet"}}'
            ']}',
      );

      final progress = n.checklistProgress;
      expect(progress.done, 1);
      expect(progress.total, 2);
    });

    test('checklist progress is zero without a checklist', () {
      final progress = note.checklistProgress;
      expect(progress.done, 0);
      expect(progress.total, 0);
    });
  });

  group('Note content status', () {
    Note withContent(String content) => Note(
          id: 'broken-id',
          title: 'Title',
          content: content,
          pinned: false,
          updatedAt: DateTime(2025, 11, 14),
        );

    test('valid delta is parseable', () {
      final n = withContent(r'{"ops":[{"insert":"Hello\n"}]}');
      expect(n.contentStatus, NoteContentStatus.valid);
      expect(n.plainText, 'Hello\n');
    });

    test('empty content variants are empty', () {
      expect(withContent('').contentStatus, NoteContentStatus.empty);
      expect(withContent('{}').contentStatus, NoteContentStatus.empty);
      expect(withContent('{"ops":[]}').contentStatus, NoteContentStatus.empty);
      expect(withContent('[]').contentStatus, NoteContentStatus.empty);
    });

    test('truncated JSON is unparseable and is not blanked', () {
      final n = withContent('{"ops":[{"insert":"Truncated');
      expect(n.contentStatus, NoteContentStatus.unparseable);
      expect(_codec.toDocument(n.content).isEmpty(), isTrue);
      expect(n.plainText, isEmpty);
      expect(n.searchableText, contains('Truncated'));
      expect(n.content, '{"ops":[{"insert":"Truncated');
    });

    test('non-list JSON is unparseable', () {
      expect(
        withContent('{"ops":"not-a-list"}').contentStatus,
        NoteContentStatus.unparseable,
      );
      expect(withContent('"a string"').contentStatus,
          NoteContentStatus.unparseable);
      expect(withContent('{"foo":"bar"}').contentStatus,
          NoteContentStatus.unparseable);
      expect(withContent('null').contentStatus, NoteContentStatus.unparseable);
    });

    test('malformed unknown embeds are unparseable', () {
      expect(
        withContent(
          r'{"ops":[{"insert":{"image":"a","video":"b"}},{"insert":"\n"}]}',
        ).contentStatus,
        NoteContentStatus.unparseable,
      );
      expect(
        withContent(r'{"ops":[{"insert":{}},{"insert":"\n"}]}').contentStatus,
        NoteContentStatus.unparseable,
      );
    });

    test('a single-key unknown embed is preserved as valid', () {
      final n = withContent(
        r'{"ops":[{"insert":{"custom":"payload"}},{"insert":"\n"}]}',
      );
      expect(n.contentStatus, NoteContentStatus.valid);
    });
  });
}
