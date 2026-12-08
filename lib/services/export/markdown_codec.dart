import 'dart:convert';

import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';

/// Converts between a [Note] and the Markdown representation used by exports.
///
/// The Markdown is intentionally plain: YAML front matter followed by the
/// note body rendered from the Quill Delta. It opens fine in Obsidian, Finder
/// or any text editor with no Fox installed.
class MarkdownCodec {
  MarkdownCodec._();

  /// Reserved directory for notes that have no folder.
  static const String unfiledDirectory = 'markdown/Unfiled';

  /// Markdown directory per folder id, built from the folder path so nesting
  /// survives and same-named folders stay apart. [unfiledDirectory] is reserved
  /// for notes without a folder.
  static Map<String, String> folderDirectories(List<Folder> folders) {
    final byId = <String, Folder>{
      for (final folder in folders) folder.id: folder,
    };
    final directories = <String, String>{};
    final taken = <String>{unfiledDirectory};
    for (final folder in folders) {
      _directoryOf(folder.id, byId, directories, taken);
    }
    return directories;
  }

  static String _directoryOf(
    String id,
    Map<String, Folder> byId,
    Map<String, String> directories,
    Set<String> taken,
  ) {
    final cached = directories[id];
    if (cached != null) return cached;
    final folder = byId[id];
    if (folder == null) return unfiledDirectory;
    final parent = folder.parentId;
    final parentDirectory = parent != null && byId.containsKey(parent)
        ? _directoryOf(parent, byId, directories, taken)
        : 'markdown';
    final segment = safeFileName(folder.name, fallback: 'Unfiled');
    final resolved = _uniquePath('$parentDirectory/$segment', taken);
    directories[id] = resolved;
    return resolved;
  }

  /// Archive path for every note, in the directory of the note's folder.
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

  /// Archive path for one note, made unique against [usedPaths].
  static String _uniqueNotePath(
    String directory,
    String base,
    Set<String> usedPaths,
  ) {
    var candidate = '$directory/$base.md';
    var suffix = 2;
    while (!usedPaths.add(candidate)) {
      candidate = '$directory/$base ($suffix).md';
      suffix++;
    }
    return candidate;
  }

  /// Adds a ` (2)`, ` (3)` suffix until [candidate] stops colliding.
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
  ///
  /// [folderName] is the folder's display name, or null for unfiled notes.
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

  /// Renders a note's Delta as Markdown, without front matter.
  static String deltaToMarkdown(Note note) {
    final ops = _decodeOps(note.content);
    final builder = _MarkdownBuilder();
    ops.forEach(builder.addOp);
    return builder.finish();
  }

  /// Converts plain text (Markdown or `.txt`) into Quill Delta JSON.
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

  /// Turns a note title into a safe cross-platform file name.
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
    if (attributes['code-block'] == true) {
      return '    $text';
    }
    final quote = attributes['blockquote'] == true;
    final list = attributes['list'];
    final prefix = switch (list) {
      'ordered' => '1. ',
      'bullet' || 'checked' || 'unchecked' => '- ',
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

/// Accumulates Markdown lines while walking a Quill Delta's ops.
class _MarkdownBuilder {
  final List<String> _lines = [];
  StringBuffer _current = StringBuffer();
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
      } else if (_current.isEmpty && MarkdownCodec._hasBlockAttributes(attrs)) {
        _blockAttributes = attrs;
      }
      if (segments[i].isNotEmpty) {
        _current.write(MarkdownCodec._inline(segments[i], attrs));
      }
    }
  }

  /// Quill normally stores line attributes on the newline op, but some
  /// documents carry them on the text op instead.
  void _endLine(Map<String, Object?> attrs) {
    final lineAttributes =
        MarkdownCodec._hasBlockAttributes(attrs) ? attrs : _blockAttributes;
    _lines.add(MarkdownCodec._renderLine(_current.toString(), lineAttributes));
    _current = StringBuffer();
    _blockAttributes = const {};
  }

  String finish() {
    if (_current.isNotEmpty) {
      _lines.add(
          MarkdownCodec._renderLine(_current.toString(), _blockAttributes));
    }
    while (_lines.isNotEmpty && _lines.last.trim().isEmpty) {
      _lines.removeLast();
    }
    return _lines.join('\n');
  }
}
