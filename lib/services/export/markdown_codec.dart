import 'dart:convert';

import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';

/// Converts between a [Note] and the Markdown representation used by exports.
/// The output opens in Obsidian, Finder or any editor with no Fox List installed.
class MarkdownCodec {
  MarkdownCodec._();

  static const String unfiledDirectory = 'markdown/Unfiled';

  /// Directory per folder id, built from the folder path so nesting survives.
  static Map<String, String> folderDirectories(List<Folder> folders) {
    final byId = <String, Folder>{
      for (final folder in folders) folder.id: folder,
    };
    final directories = <String, String>{};
    final taken = <String>{unfiledDirectory};
    for (final folder in folders) {
      _directoryOf(folder.id, byId, directories, taken, <String>{});
    }
    return directories;
  }

  static String _directoryOf(
    String id,
    Map<String, Folder> byId,
    Map<String, String> directories,
    Set<String> taken,
    Set<String> visiting,
  ) {
    final cached = directories[id];
    if (cached != null) return cached;
    final folder = byId[id];
    if (folder == null) return unfiledDirectory;
    if (!visiting.add(id)) return 'markdown';
    final parent = folder.parentId;
    final parentDirectory = parent != null && byId.containsKey(parent)
        ? _directoryOf(parent, byId, directories, taken, visiting)
        : 'markdown';
    visiting.remove(id);
    final segment = safeFileName(folder.name, fallback: 'Unfiled');
    final resolved = _uniquePath('$parentDirectory/$segment', taken);
    directories[id] = resolved;
    return resolved;
  }

  static List<({String path, String markdown})> noteFiles(
    List<Note> notes,
    List<Folder> folders,
  ) {
    final directories = folderDirectories(folders);
    final names = <String, String>{
      for (final folder in folders) folder.id: folder.name,
    };
    final usedPaths = <String>{};
    return [
      for (final note in notes)
        (
          path: _uniqueNotePath(
            directories[note.folderId] ?? unfiledDirectory,
            safeFileName(note.title),
            usedPaths,
          ),
          markdown: noteToMarkdown(
            note,
            folderName: names[note.folderId],
          ),
        ),
    ];
  }

  static String _uniqueNotePath(
    String directory,
    String base,
    Set<String> usedPaths,
  ) {
    var candidate = '$directory/$base.md';
    var suffix = 2;
    // Lower-cased: "Plan" and "plan" are one file on some filesystems.
    while (!usedPaths.add(candidate.toLowerCase())) {
      candidate = '$directory/$base ($suffix).md';
      suffix++;
    }
    return candidate;
  }

  static String _uniquePath(String candidate, Set<String> taken) {
    var resolved = candidate;
    var suffix = 2;
    while (!taken.add(resolved)) {
      resolved = '$candidate ($suffix)';
      suffix++;
    }
    return resolved;
  }

  /// Renders [note] as Markdown with front matter.
  static String noteToMarkdown(Note note, {String? folderName}) {
    final buffer = StringBuffer()
      ..writeln('---')
      ..writeln('id: ${_yamlString(note.id)}')
      ..writeln('title: ${_yamlString(note.title)}')
      ..writeln(
        'updatedAt: ${_yamlString(note.updatedAt.toUtc().toIso8601String())}',
      )
      ..writeln('pinned: ${note.pinned}');
    if (note.tags.isNotEmpty) {
      buffer.writeln(
        'tags: [${note.tags.map(_yamlString).join(', ')}]',
      );
    }
    final color = note.color;
    if (color != null) {
      buffer.writeln('color: ${_yamlString(color)}');
    }
    if (folderName != null) {
      buffer.writeln('folder: ${_yamlString(folderName)}');
    }
    buffer
      ..writeln('---')
      ..writeln();

    final body = deltaToMarkdown(note);
    buffer.write(body.isEmpty ? _fallbackBody(note) : body);
    return buffer.toString();
  }

  static String deltaToMarkdown(Note note) {
    final ops = _decodeOps(note.content);
    final builder = _MarkdownBuilder();
    ops.forEach(builder.addOp);
    return builder.finish();
  }

  /// Parses the block structure [deltaToMarkdown] writes back into Delta JSON.
  ///
  /// Restores H1-H3 headings and fenced code blocks and removes the backslash
  /// escapes [deltaToMarkdown] adds to literal heading and fence lines.
  /// Everything else stays literal text, so this reads an exported note's
  /// body, not full Markdown.
  static String markdownToDelta(String markdown) {
    final ops = <Map<String, Object?>>[];
    var fenceWidth = 0;
    for (final line in markdown.replaceAll('\r\n', '\n').split('\n')) {
      if (fenceWidth > 0) {
        if (_closesFence(line, fenceWidth)) {
          fenceWidth = 0;
        } else {
          _addLine(ops, line, const {'code-block': true});
        }
        continue;
      }
      final parsed = _parseLine(line);
      if (parsed.fenceWidth > 0) {
        fenceWidth = parsed.fenceWidth;
      } else {
        _addLine(ops, parsed.text, parsed.attributes);
      }
    }
    if (ops.isEmpty) ops.add({'insert': '\n'});
    return jsonEncode(ops);
  }

  static ({int fenceWidth, String text, Map<String, Object?>? attributes})
      _parseLine(String line) {
    final unescaped = _unescape(line);
    if (unescaped != null) {
      return (fenceWidth: 0, text: unescaped, attributes: null);
    }
    final indent = _blockIndent(line);
    final content = line.substring(indent.length);
    final width = _leadingBackticks(content);
    if (width >= 3) return (fenceWidth: width, text: '', attributes: null);
    final header = RegExp('^(#{1,3}) ').firstMatch(content);
    if (header == null) return (fenceWidth: 0, text: line, attributes: null);
    final level = (header.group(1) ?? '').length;
    return (
      fenceWidth: 0,
      text: content.substring(level + 1),
      attributes: {'header': level},
    );
  }

  static String? _unescape(String line) {
    final indent = _blockIndent(line);
    final content = line.substring(indent.length);
    if (!content.startsWith(r'\') || content.length <= 1) return null;
    final rest = content.substring(1);
    if (!rest.startsWith(r'\') && !_isEscapable(rest)) return null;
    return '$indent$rest';
  }

  static int _leadingBackticks(String line) {
    var count = 0;
    while (count < line.length && line[count] == '`') {
      count++;
    }
    return count;
  }

  /// A closing fence is a run of backticks at least as wide as the opening
  /// one; a code line that merely starts with backticks stays inside.
  static bool _closesFence(String line, int fenceWidth) {
    final fence = line.trim();
    if (fence.length < fenceWidth) return false;
    for (var i = 0; i < fence.length; i++) {
      if (fence[i] != '`') return false;
    }
    return true;
  }

  static bool _isEscapable(String content) {
    return RegExp('^#{1,3} ').hasMatch(content) || content.startsWith('```');
  }

  static String _escapeLine(String line) {
    final indent = _blockIndent(line);
    final content = line.substring(indent.length);
    if (content.startsWith(r'\') || _isEscapable(content)) {
      return '$indent\\$content';
    }
    return line;
  }

  /// GFM accepts up to three spaces before block syntax; four starts an
  /// indented code block.
  static String _blockIndent(String line) {
    var count = 0;
    while (count < 3 && count < line.length && line[count] == ' ') {
      count++;
    }
    return line.substring(0, count);
  }

  static void _addLine(
    List<Map<String, Object?>> ops,
    String text,
    Map<String, Object?>? attributes,
  ) {
    if (text.isNotEmpty) ops.add({'insert': text});
    ops.add({
      'insert': '\n',
      if (attributes != null) 'attributes': attributes,
    });
  }

  static String plainTextToContent(String text) {
    final normalized = text.replaceAll('\r\n', '\n');
    final ops = <Map<String, Object?>>[];
    final lines = normalized.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].isNotEmpty) ops.add({'insert': lines[i]});
      if (i < lines.length - 1) ops.add({'insert': '\n'});
    }
    if (ops.isEmpty) ops.add({'insert': '\n'});
    final last = ops.last['insert'];
    if (last is String && !last.endsWith('\n')) ops.add({'insert': '\n'});
    return jsonEncode(ops);
  }

  static String safeFileName(String title, {String fallback = 'Untitled'}) {
    var name = title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // A leading dot hides the file on Unix, a trailing dot breaks Windows.
    name = name.replaceAll(RegExp(r'^[.]+|[.]+$'), '').trim();
    if (name.isEmpty) name = fallback;
    if (name.length > 80) {
      name = name.substring(0, 80).trim();
      if (name.isEmpty) name = fallback;
    }
    return name;
  }

  static bool _hasBlockAttributes(Map<String, Object?> attributes) {
    return attributes['header'] != null ||
        attributes['list'] != null ||
        attributes['blockquote'] == true ||
        attributes['code-block'] == true;
  }

  static String _renderLine(String text, Map<String, Object?> attributes) {
    if (text.isEmpty) return '';
    final header = attributes['header'];
    if (header is int && header > 0 && header <= 6) {
      return '${'#' * header} $text';
    }
    final quote = attributes['blockquote'] == true;
    final list = attributes['list'];
    // Quill stores task-list state in the line's `list` attribute, so a
    // checked item becomes GitHub task-list syntax, not a plain bullet.
    final prefix = switch (list) {
      'ordered' => '1. ',
      'bullet' => '- ',
      'checked' => '- [x] ',
      'unchecked' => '- [ ] ',
      _ => '',
    };
    if (quote) return '> $prefix$text';
    return '$prefix$text';
  }

  static String _inline(String text, Map<String, Object?> attributes) {
    var result = text;
    if (attributes['code'] == true) return '`$result`';
    if (attributes['bold'] == true) result = '**$result**';
    if (attributes['italic'] == true) result = '*$result*';
    if (attributes['strike'] == true) result = '~~$result~~';
    if (attributes['underline'] == true) result = '<u>$result</u>';
    final link = attributes['link'];
    if (link is String && link.isNotEmpty) result = '[$result]($link)';
    return result;
  }

  static String _fallbackBody(Note note) {
    final plain = note.plainText.trim();
    return plain.isEmpty ? '' : '$plain\n';
  }

  static String _yamlString(String value) => jsonEncode(value);

  static List<dynamic> _decodeOps(String content) {
    if (content.isEmpty) return const [];
    try {
      final decoded = jsonDecode(content);
      final ops = decoded is Map ? decoded['ops'] : decoded;
      return ops is List ? ops : const [];
    } on FormatException {
      return const [];
    }
  }
}

class _MarkdownBuilder {
  final List<String> _lines = [];
  final List<String> _code = [];
  final List<({String text, Map<String, Object?> attributes})> _pieces = [];
  Map<String, Object?> _blockAttributes = const {};

  void addOp(Object? op) {
    if (op is! Map) return;
    final insert = op['insert'];
    if (insert is! String) return; // Embedded objects are not exported.
    final attributes = op['attributes'];
    final attrs = attributes is Map
        ? attributes.cast<String, Object?>()
        : const <String, Object?>{};

    final segments = insert.split('\n');
    for (var i = 0; i < segments.length; i++) {
      if (i > 0) {
        _endLine(attrs);
      } else if (_pieces.isEmpty && MarkdownCodec._hasBlockAttributes(attrs)) {
        _blockAttributes = attrs;
      }
      if (segments[i].isNotEmpty) {
        _pieces.add((text: segments[i], attributes: attrs));
      }
    }
  }

  /// Quill normally stores line attributes on the newline op, but some
  /// documents carry them on the text op instead.
  void _endLine(Map<String, Object?> attrs) {
    final lineAttributes =
        MarkdownCodec._hasBlockAttributes(attrs) ? attrs : _blockAttributes;
    if (lineAttributes['code-block'] == true) {
      _code.add(_pieces.map((piece) => piece.text).join());
    } else {
      _flushCode();
      final inlined = _pieces
          .map(
            (piece) => MarkdownCodec._inline(piece.text, piece.attributes),
          )
          .join();
      _appendLine(inlined, lineAttributes);
    }
    _pieces.clear();
    _blockAttributes = const {};
  }

  void _appendLine(String text, Map<String, Object?> lineAttributes) {
    final header = lineAttributes['header'];
    final isHeading = header is int && header > 0 && header <= 6;
    final rendered = MarkdownCodec._renderLine(text, lineAttributes);
    _lines.add(
      isHeading ? rendered : MarkdownCodec._escapeLine(rendered),
    );
  }

  /// One fence per run of code lines, as Markdown expects.
  void _flushCode() {
    if (_code.isEmpty) return;
    var longestRun = 0;
    for (final line in _code) {
      for (final match in RegExp('`+').allMatches(line)) {
        final run = match.end - match.start;
        if (run > longestRun) longestRun = run;
      }
    }
    final fence = '`' * (longestRun + 1 > 3 ? longestRun + 1 : 3);
    _lines
      ..add(fence)
      ..addAll(_code)
      ..add(fence);
    _code.clear();
  }

  String finish() {
    if (_pieces.isNotEmpty) _endLine(const {});
    _flushCode();
    while (_lines.isNotEmpty && _lines.last.trim().isEmpty) {
      _lines.removeLast();
    }
    return _lines.join('\n');
  }
}
