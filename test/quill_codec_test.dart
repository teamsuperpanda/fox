import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/editor/quill_codec.dart';

void main() {
  group('NoteContentCodec', () {
    const codec = NoteContentCodec();

    test('round-trips a document without changing the Delta JSON format', () {
      final document = Document.fromJson([
        {'insert': 'Hello'},
        {
          'insert': ' World',
          'attributes': {'bold': true},
        },
        {'insert': '\n'},
      ]);

      final content = codec.fromDocument(document);

      expect(
        jsonDecode(content.deltaJson),
        [
          {'insert': 'Hello'},
          {
            'insert': ' World',
            'attributes': {'bold': true},
          },
          {'insert': '\n'},
        ],
      );
      expect(content.plainText, 'Hello World\n');
      expect(codec.plainTextOf(content.deltaJson), 'Hello World\n');
      expect(
          codec.toDocument(content.deltaJson).toPlainText(), 'Hello World\n');
    });

    test('empty content decodes to an empty document', () {
      final document = codec.toDocument('');

      expect(document.isEmpty(), isTrue);
      expect(codec.plainTextOf(''), '');
    });

    test('empty ops list decodes to an empty document', () {
      expect(codec.toDocument('{"ops":[]}').isEmpty(), isTrue);
      expect(codec.toDocument('[]').isEmpty(), isTrue);
      expect(codec.plainTextOf('{"ops":[]}'), '');
    });

    test('accepts ops wrapped in a map', () {
      final document = codec.toDocument(
        r'{"ops":[{"insert":"wrapped\n"}]}',
      );

      expect(document.toPlainText(), contains('wrapped'));
    });

    test('truncated JSON falls back to an empty document', () {
      final document = codec.toDocument('{"ops":[{"insert":"hi');

      expect(document.isEmpty(), isTrue);
      expect(codec.plainTextOf('{"ops":[{"insert":"hi'), '');
    });

    test('malformed JSON falls back to an empty document', () {
      final document = codec.toDocument('{invalid}');

      expect(document.isEmpty(), isTrue);
      expect(codec.plainTextOf('{invalid}'), '');
    });

    test('unknown embed payloads do not throw', () {
      const payload =
          r'{"ops":[{"insert":{"unknownEmbed":{"id":"x"}}},{"insert":"\n"}]}';

      late Document document;
      expect(() => document = codec.toDocument(payload), returnsNormally);
      expect(() => codec.plainTextOf(payload), returnsNormally);
      expect(document.toPlainText(), isA<String>());
    });

    test('an image embed leaves no placeholder in the plain text', () {
      final document = Document.fromJson([
        {'insert': 'Text\n'},
        {
          'insert': {'image': 'attachments/a.jpg'},
        },
        {'insert': '\n'},
      ]);

      final content = codec.fromDocument(document);

      expect(content.plainText.trim(), 'Text');
      expect(content.plainText, isNot(contains('\uFFFC')));
      expect(codec.plainTextOf(content.deltaJson), isNot(contains('\uFFFC')));
    });

    test('non-list ops payload falls back to empty', () {
      expect(codec.toDocument('{"ops":"nope"}').isEmpty(), isTrue);
      expect(codec.toDocument('42').isEmpty(), isTrue);
    });

    test('link attributes survive a round trip', () {
      final document = Document.fromJson([
        {
          'insert': 'Call us',
          'attributes': {'link': 'tel:12345'},
        },
        {
          'insert': ' or read',
          'attributes': {'link': 'https://example.com/notes'},
        },
        {'insert': '\n'},
      ]);

      final content = codec.fromDocument(document);
      final decoded = codec.toDocument(content.deltaJson);

      expect(
        decoded.toDelta().toJson().first['attributes'],
        {'link': 'tel:12345'},
      );
      expect(
        decoded.toPlainText(),
        document.toPlainText(),
      );
      expect(content.plainText.contains('Call us'), isTrue);
      expect(codec.isValidOps(jsonDecode(content.deltaJson) as List), isTrue);
    });

    test('an image-only body still counts as content', () {
      final content = codec.fromDocument(
        Document.fromJson([
          {
            'insert': {'image': 'attachments/a.jpg'},
          },
          {'insert': '\n'},
        ]),
      );

      expect(content.plainText.trim(), isEmpty);
      expect(content.hasContent, isTrue);
    });

    test('hasContent is false for an empty body', () {
      expect(codec.fromDocument(Document()).hasContent, isFalse);
      expect(
        codec
            .fromDocument(Document.fromJson([
              {'insert': '\n'}
            ]))
            .hasContent,
        isFalse,
      );
    });
  });
}
