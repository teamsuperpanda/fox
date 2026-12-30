import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/export_encryption.dart';
import 'package:fox/services/export/export_service.dart';
import 'package:fox/services/export/markdown_codec.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:package_info_plus/package_info_plus.dart';

import 'test_helpers.dart';

void main() {
  late Directory tempDir;
  late FoxExporter exporter;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fox_export_test');
    exporter = FoxExporter(
      clock: () => DateTime(2026, 11, 7, 9, 30),
      appVersion: () async => '3.0.0+21',
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  Archive decodeArchive(ExportResult result) =>
      ZipDecoder().decodeBytes(result.bytes);

  String renderGfm(String markdown) => md.markdownToHtml(
        markdown,
        extensionSet: md.ExtensionSet.gitHubWeb,
      );

  test('writes the zip with JSON, Markdown and README', () async {
    final notes = [
      makeNote(
        id: 'note-1',
        title: 'Groceries',
        content: r'[{"insert":"milk and eggs\n"}]',
        tags: ['home'],
        folderId: 'folder-1',
        color: '#FF5252',
        updatedAt: DateTime.utc(2026, 3, 4),
      ),
      makeNote(id: 'note-2', title: 'Ideas', content: '[]'),
    ];
    final folders = [
      Folder(
        id: 'folder-1',
        name: 'Home',
        createdAt: DateTime.utc(2026),
      ),
    ];

    final result = await exporter.export(
      notes: notes,
      folders: folders,
      settings: Settings(
        showTagFilter: false,
        standaloneTags: const ['idea'],
      ),
      outputDirectory: tempDir,
    );

    expect(result.noteCount, 2);
    expect(result.folderCount, 1);
    expect(
      result.archive.path,
      endsWith('fox-export-20261107-0930.zip'),
    );
    expect(result.archive.existsSync(), isTrue);

    final archive = decodeArchive(result);
    expect(archive.findFile(FoxExportArchive.jsonFileName), isNotNull);
    expect(archive.findFile('README.txt'), isNotNull);
    expect(archive.findFile('markdown/Home/Groceries.md'), isNotNull);
    expect(archive.findFile('markdown/Unfiled/Ideas.md'), isNotNull);

    final envelope = FoxExportArchive.decode(
      utf8.decode(
        archive.findFile(FoxExportArchive.jsonFileName)!.content,
      ),
    );
    expect(envelope.notes, hasLength(2));
    expect(envelope.folders, hasLength(1));
    final exportedSettings = (jsonDecode(
      utf8.decode(
        archive.findFile(FoxExportArchive.jsonFileName)!.content,
      ),
    ) as Map<String, dynamic>)['settings'] as Map<String, dynamic>;
    expect(exportedSettings, containsPair('themeMode', 'system'));
    expect(exportedSettings, containsPair('showTagFilter', false));
    expect(exportedSettings, containsPair('standaloneTags', ['idea']));

    final markdown = utf8.decode(
      archive.findFile('markdown/Home/Groceries.md')!.content,
    );
    expect(markdown, startsWith('---\n'));
    expect(markdown, contains('id: "note-1"'));
    expect(markdown, contains('title: "Groceries"'));
    expect(markdown, contains('tags: ["home"]'));
    expect(markdown, contains('color: "#FF5252"'));
    expect(markdown, contains('folder: "Home"'));
    expect(markdown, contains('milk and eggs'));

    final readme = utf8.decode(archive.findFile('README.txt')!.content);
    expect(readme, contains('fox-backup.json'));
    expect(readme, contains('schemaVersion'));
  });

  test('does not mutate the notes it exports', () async {
    final notes = [
      makeNote(id: 'note-1', title: 'Groceries', tags: ['home']),
    ];
    final before = jsonEncode(notes.single.toMap());

    await exporter.export(
      notes: notes,
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );

    expect(jsonEncode(notes.single.toMap()), before);
    expect(notes, hasLength(1));
  });

  test('reports progress while writing', () async {
    final updates = <ExportProgress>[];
    final notes = [
      for (var i = 0; i < 40; i++) makeNote(id: 'n$i', title: 'Note $i'),
    ];

    await exporter.export(
      notes: notes,
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
      onProgress: updates.add,
    );

    expect(updates, isNotEmpty);
    expect(updates.last.stage, 'done');
    expect(updates.last.completed, 40);
    expect(updates.any((u) => u.stage == 'zip'), isTrue);
  });

  test('gives duplicate titles distinct file names', () async {
    final result = await exporter.export(
      notes: [
        makeNote(id: 'a', title: 'Same'),
        makeNote(id: 'b', title: 'Same'),
      ],
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );

    final archive = decodeArchive(result);
    expect(archive.findFile('markdown/Unfiled/Same.md'), isNotNull);
    expect(archive.findFile('markdown/Unfiled/Same (2).md'), isNotNull);
  });

  test('writes the installed app version into the envelope', () async {
    PackageInfo.setMockInitialValues(
      appName: 'Fox List',
      packageName: 'dev.teamsuperpanda.fox',
      version: '4.1.2',
      buildNumber: '34',
      buildSignature: '',
    );
    final plain = FoxExporter(clock: () => DateTime(2026, 11, 7, 9, 30));

    final result = await plain.export(
      notes: [makeNote(id: 'note-1')],
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );

    final envelope = FoxExportArchive.decode(
      utf8.decode(
        decodeArchive(result).findFile(FoxExportArchive.jsonFileName)!.content,
      ),
    );
    expect(envelope.appVersion, '4.1.2+34');
  });

  test('removes the previous export before writing a new one', () async {
    final stale = File('${tempDir.path}/fox-export-20260101-0000.zip')
      ..writeAsBytesSync(<int>[]);
    final unrelated = File('${tempDir.path}/notes.txt')
      ..writeAsStringSync('keep me');

    final result = await exporter.export(
      notes: [makeNote(id: 'note-1')],
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );

    expect(stale.existsSync(), isFalse);
    expect(unrelated.existsSync(), isTrue);
    expect(result.archive.existsSync(), isTrue);
    expect(
      tempDir.listSync().whereType<File>().where(
            (f) => f.path.endsWith('.zip'),
          ),
      hasLength(1),
    );
    expect(tempDir.listSync().where((e) => e.path.endsWith('.tmp')), isEmpty);
  });

  test('keeps the previous export when the new write fails', () async {
    final stale = File('${tempDir.path}/fox-export-20260101-0000.zip')
      ..writeAsStringSync('old backup');
    // Make the temp path a directory so writeAsBytes fails.
    Directory('${tempDir.path}/fox-export-20261107-0930.zip.tmp').createSync();

    await expectLater(
      exporter.export(
        notes: [makeNote(id: 'note-1')],
        folders: const [],
        settings: Settings(),
        outputDirectory: tempDir,
      ),
      throwsA(isA<FileSystemException>()),
    );

    expect(stale.existsSync(), isTrue);
  });

  group('Encrypted export', () {
    late FoxExporter fastExporter;

    setUp(() {
      fastExporter = FoxExporter(
        clock: () => DateTime(2026, 11, 7, 9, 30),
        appVersion: () async => '3.0.0+21',
        iterations: 1000,
      );
    });

    test('writes a foxenc container a passphrase can reopen', () async {
      final result = await fastExporter.export(
        notes: [makeNote(id: 'note-1', title: 'Secret')],
        folders: const [],
        settings: Settings(),
        outputDirectory: tempDir,
        passphrase: 'correct horse battery',
      );

      expect(result.encrypted, isTrue);
      expect(result.archive.path, endsWith('fox-export-20261107-0930.foxenc'));
      expect(ExportEncryption.isEncrypted(result.bytes), isTrue);

      final zip = await ExportEncryption.unseal(
        result.bytes,
        'correct horse battery',
      );
      final archive = ZipDecoder().decodeBytes(zip);
      expect(archive.findFile(FoxExportArchive.jsonFileName), isNotNull);
      expect(archive.findFile('markdown/Unfiled/Secret.md'), isNotNull);
    });

    test('the wrong passphrase cannot reopen the container', () async {
      final result = await fastExporter.export(
        notes: [makeNote(id: 'note-1')],
        folders: const [],
        settings: Settings(),
        outputDirectory: tempDir,
        passphrase: 'correct horse battery',
      );

      await expectLater(
        ExportEncryption.unseal(result.bytes, 'wrong horse battery'),
        throwsA(isA<ExportDecryptionException>()),
      );
    });

    test('replaces an earlier encrypted export', () async {
      final stale = File('${tempDir.path}/fox-export-20260101-0000.foxenc')
        ..writeAsStringSync('old');

      await fastExporter.export(
        notes: [makeNote(id: 'note-1')],
        folders: const [],
        settings: Settings(),
        outputDirectory: tempDir,
        passphrase: 'correct horse battery',
      );

      expect(stale.existsSync(), isFalse);
      expect(
        tempDir.listSync().where((e) => e.path.endsWith('.foxenc')),
        hasLength(1),
      );
    });
  });

  group('Markdown tree', () {
    Folder folder(String id, String name, {String? parentId}) => Folder(
          id: id,
          name: name,
          createdAt: DateTime.utc(2026),
          parentId: parentId,
        );

    test('keeps same-named folders apart', () async {
      final result = await exporter.export(
        notes: [
          makeNote(id: 'a', title: 'Plan', folderId: 'f1'),
          makeNote(id: 'b', title: 'Plan', folderId: 'f2'),
        ],
        folders: [folder('f1', 'Same'), folder('f2', 'Same')],
        settings: Settings(),
        outputDirectory: tempDir,
      );

      final archive = decodeArchive(result);
      expect(archive.findFile('markdown/Same/Plan.md'), isNotNull);
      expect(archive.findFile('markdown/Same (2)/Plan.md'), isNotNull);
    });

    test('does not merge a folder named Unfiled with unfiled notes', () async {
      final result = await exporter.export(
        notes: [
          makeNote(id: 'a', title: 'In folder', folderId: 'f1'),
          makeNote(id: 'b', title: 'No folder'),
        ],
        folders: [folder('f1', 'Unfiled')],
        settings: Settings(),
        outputDirectory: tempDir,
      );

      final archive = decodeArchive(result);
      expect(archive.findFile('markdown/Unfiled (2)/In folder.md'), isNotNull);
      expect(archive.findFile('markdown/Unfiled/No folder.md'), isNotNull);
    });

    test('nests a folder under its parent', () async {
      final result = await exporter.export(
        notes: [makeNote(id: 'a', title: 'Client', folderId: 'child')],
        folders: [
          folder('parent', 'Work'),
          folder('child', 'Clients', parentId: 'parent'),
        ],
        settings: Settings(),
        outputDirectory: tempDir,
      );

      expect(
        decodeArchive(result).findFile('markdown/Work/Clients/Client.md'),
        isNotNull,
      );
    });

    test('keeps case-only duplicate titles apart', () async {
      final result = await exporter.export(
        notes: [
          makeNote(id: 'a', title: 'Plan'),
          makeNote(id: 'b', title: 'plan'),
        ],
        folders: const [],
        settings: Settings(),
        outputDirectory: tempDir,
      );

      final archive = decodeArchive(result);
      expect(archive.findFile('markdown/Unfiled/Plan.md'), isNotNull);
      expect(archive.findFile('markdown/Unfiled/plan (2).md'), isNotNull);
    });

    test('breaks a folder parent cycle without recursing forever', () {
      final directories = MarkdownCodec.folderDirectories([
        folder('x', 'X', parentId: 'y'),
        folder('y', 'Y', parentId: 'x'),
      ]);

      expect(directories.keys, containsAll(<String>['x', 'y']));
    });
  });

  test('README describes only what ships', () async {
    final result = await exporter.export(
      notes: [makeNote(id: 'note-1')],
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );

    final readme =
        utf8.decode(decodeArchive(result).findFile('README.txt')!.content);
    expect(readme, contains('fox-backup.json'));
    expect(readme, isNot(contains('choose Import')));
    expect(readme, contains('Import fox-backup.json'));
  });

  test('exports 500 notes in under five seconds', () async {
    final notes = [
      for (var i = 0; i < 500; i++)
        makeNote(
          id: 'note-$i',
          title: 'Note number $i',
          content: r'[{"insert":"Body of note $i with some words\n"}]',
          tags: ['tag${i % 10}'],
          updatedAt: DateTime.utc(2026).add(Duration(minutes: i)),
        ),
    ];

    final stopwatch = Stopwatch()..start();
    final result = await exporter.export(
      notes: notes,
      folders: const [],
      settings: Settings(),
      outputDirectory: tempDir,
    );
    stopwatch.stop();

    expect(result.noteCount, 500);
    expect(
      stopwatch.elapsed,
      lessThan(const Duration(seconds: 5)),
      reason: 'export of 500 notes must stay under the 5s budget',
    );
    expect(decodeArchive(result).files.length, 502);
  });

  group('MarkdownCodec', () {
    test('renders headings, lists and inline styles', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {
            'insert': 'Title',
            'attributes': {'header': 2},
          },
          {'insert': '\n'},
          {
            'insert': 'bold',
            'attributes': {'bold': true},
          },
          {'insert': '\n'},
          {
            'insert': 'one',
            'attributes': {'list': 'bullet'},
          },
          {'insert': '\n'},
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(markdown, '## Title\n**bold**\n- one');
    });

    test('renders checklists as task-list syntax', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {'insert': 'milk'},
          {
            'insert': '\n',
            'attributes': {'list': 'unchecked'},
          },
          {'insert': 'eggs'},
          {
            'insert': '\n',
            'attributes': {'list': 'checked'},
          },
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(markdown, '- [ ] milk\n- [x] eggs');
    });

    test('renders code blocks as a single fence', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {'insert': 'run'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
          {'insert': 'the thing'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
          {'insert': 'after'},
          {'insert': '\n'},
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(markdown, '```\nrun\nthe thing\n```\nafter');
    });

    test('round-trips headings and code blocks', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {
            'insert': 'One',
            'attributes': {'header': 1},
          },
          {
            'insert': '\n',
            'attributes': {'header': 1},
          },
          {
            'insert': 'Two',
            'attributes': {'header': 2},
          },
          {
            'insert': '\n',
            'attributes': {'header': 2},
          },
          {
            'insert': 'Three',
            'attributes': {'header': 3},
          },
          {
            'insert': '\n',
            'attributes': {'header': 3},
          },
          {'insert': 'code'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(markdown, '# One\n## Two\n### Three\n```\ncode\n```');

      final restored = makeNote(
        id: 'n',
        title: '',
        content: MarkdownCodec.markdownToDelta(markdown),
      );
      expect(MarkdownCodec.deltaToMarkdown(restored), markdown);
    });

    test('ignores headings deeper than H3 when importing', () {
      final content = MarkdownCodec.markdownToDelta('#### Deep\nplain');
      expect(jsonDecode(content), [
        {'insert': '#### Deep'},
        {'insert': '\n'},
        {'insert': 'plain'},
        {'insert': '\n'},
      ]);
    });

    test('uses a fence longer than the longest backtick run in code', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {'insert': 'before ``` inline'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
          {'insert': '````'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
          {'insert': 'after'},
          {'insert': '\n'},
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(
        markdown,
        '`````\nbefore ``` inline\n````\n`````\nafter',
      );

      final restored = makeNote(
        id: 'n',
        title: '',
        content: MarkdownCodec.markdownToDelta(markdown),
      );
      expect(MarkdownCodec.deltaToMarkdown(restored), markdown);
    });

    test('escapes a literal fence and round-trips it as text', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {'insert': '``` not a fence'},
          {'insert': '\n'},
          {'insert': '```` also text'},
          {'insert': '\n'},
          {'insert': 'next paragraph'},
          {'insert': '\n'},
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(
        markdown,
        '\\``` not a fence\n\\```` also text\nnext paragraph',
      );

      final delta = MarkdownCodec.markdownToDelta(markdown);
      final ops = jsonDecode(delta) as List;
      expect(
        ops.whereType<Map<Object?, Object?>>().where(
              (op) => (op['attributes'] as Map?)?['code-block'] == true,
            ),
        isEmpty,
      );
      final restored = makeNote(id: 'n', title: '', content: delta);
      expect(MarkdownCodec.deltaToMarkdown(restored), markdown);
    });

    test('escapes literal fences indented by zero to three spaces', () {
      for (var indent = 0; indent <= 3; indent++) {
        final note = makeNote(
          id: 'n',
          title: '',
          content: jsonEncode([
            {'insert': '${' ' * indent}```'},
            {'insert': '\n'},
            {'insert': 'body after literal fence'},
            {'insert': '\n'},
          ]),
        );

        final markdown = MarkdownCodec.deltaToMarkdown(note);
        expect(
          markdown,
          '${' ' * indent}\\```\nbody after literal fence',
          reason: 'indent $indent',
        );

        final html = renderGfm(markdown);
        expect(html, isNot(contains('<pre>')), reason: 'indent $indent');
        expect(html, contains('```'), reason: 'indent $indent');
        expect(
          html,
          contains('body after literal fence'),
          reason: 'indent $indent',
        );

        final delta = MarkdownCodec.markdownToDelta(markdown);
        final ops = jsonDecode(delta) as List;
        expect(
          ops.whereType<Map<Object?, Object?>>().where(
                (op) => (op['attributes'] as Map?)?['code-block'] == true,
              ),
          isEmpty,
          reason: 'indent $indent',
        );
        final restored = makeNote(id: 'n', title: '', content: delta);
        expect(
          MarkdownCodec.deltaToMarkdown(restored),
          markdown,
          reason: 'indent $indent',
        );
      }
    });

    test('escapes literal heading markers indented by zero to three spaces',
        () {
      for (var indent = 0; indent <= 3; indent++) {
        final note = makeNote(
          id: 'n',
          title: '',
          content: jsonEncode([
            {'insert': '${' ' * indent}# not a heading'},
            {'insert': '\n'},
            {'insert': 'body'},
            {'insert': '\n'},
          ]),
        );

        final markdown = MarkdownCodec.deltaToMarkdown(note);
        expect(
          markdown,
          '${' ' * indent}\\# not a heading\nbody',
          reason: 'indent $indent',
        );

        final html = renderGfm(markdown);
        expect(html, isNot(contains('<h1')), reason: 'indent $indent');
        expect(html, contains('# not a heading'), reason: 'indent $indent');

        final restored = makeNote(
          id: 'n',
          title: '',
          content: MarkdownCodec.markdownToDelta(markdown),
        );
        expect(
          MarkdownCodec.deltaToMarkdown(restored),
          markdown,
          reason: 'indent $indent',
        );
      }
    });

    test('renders Quill code blocks as fenced code in GFM', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {'insert': 'run'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
          {'insert': '```'},
          {
            'insert': '\n',
            'attributes': {'code-block': true},
          },
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      final html = renderGfm(markdown);
      expect(html, contains('<pre><code>'));
      expect(html, contains('run'));
      expect(html, contains('```'));
    });

    test('keeps code lines literal for both block attribute shapes', () {
      const literal = 'a *b* _c_ ~~d~~ `e` [f](g)';
      final inlineAttributes = <Map<String, Object?>>[
        {'bold': true},
        {'italic': true},
        {'strike': true},
        {'code': true},
        {'link': 'https://example.com'},
      ];
      for (final inline in inlineAttributes) {
        for (final onNewline in [true, false]) {
          final textAttributes = {
            if (!onNewline) 'code-block': true,
            ...inline,
          };
          final note = makeNote(
            id: 'n',
            title: '',
            content: jsonEncode([
              {'insert': literal, 'attributes': textAttributes},
              {
                'insert': '\n',
                if (onNewline) 'attributes': {'code-block': true},
              },
            ]),
          );

          expect(
            MarkdownCodec.deltaToMarkdown(note),
            '```\n$literal\n```',
            reason: 'inline $inline, code-block on newline: $onNewline',
          );
        }
      }
    });

    test('round-trips a paragraph starting with a heading marker', () {
      final note = makeNote(
        id: 'n',
        title: '',
        content: jsonEncode([
          {'insert': '# 1 priority'},
          {'insert': '\n'},
          {'insert': 'body'},
          {'insert': '\n'},
        ]),
      );

      final markdown = MarkdownCodec.deltaToMarkdown(note);
      expect(markdown, '\\# 1 priority\nbody');

      final delta = MarkdownCodec.markdownToDelta(markdown);
      expect(jsonDecode(delta), [
        {'insert': '# 1 priority'},
        {'insert': '\n'},
        {'insert': 'body'},
        {'insert': '\n'},
      ]);
      final restored = makeNote(id: 'n', title: '', content: delta);
      expect(MarkdownCodec.deltaToMarkdown(restored), markdown);
    });

    test('keeps a backtick-led code line inside the fence on import', () {
      final content = MarkdownCodec.markdownToDelta(
        '```\n```` not a closing fence\n```',
      );
      expect(jsonDecode(content), [
        {'insert': '```` not a closing fence'},
        {
          'insert': '\n',
          'attributes': {'code-block': true},
        },
      ]);
    });

    test('converts plain text to Delta content', () {
      final content = MarkdownCodec.plainTextToContent('first\nsecond');
      expect(jsonDecode(content), [
        {'insert': 'first'},
        {'insert': '\n'},
        {'insert': 'second'},
        {'insert': '\n'},
      ]);
    });

    test('ends Delta content with a newline', () {
      for (final text in ['first\nsecond', 'only line', 'trailing\n', '']) {
        final ops = jsonDecode(MarkdownCodec.plainTextToContent(text)) as List;
        expect(
          (ops.last as Map)['insert'],
          endsWith('\n'),
          reason: 'plainTextToContent("$text") must end with a newline',
        );
      }
    });

    test('sanitises file names', () {
      expect(MarkdownCodec.safeFileName('a/b:c*?'), 'a-b-c--');
      expect(MarkdownCodec.safeFileName('   '), 'Untitled');
      expect(MarkdownCodec.safeFileName('.hidden'), 'hidden');
      expect(MarkdownCodec.safeFileName('x' * 200).length, 80);
    });
  });
}
