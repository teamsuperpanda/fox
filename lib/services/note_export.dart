import 'dart:convert';
import 'dart:ui';

import 'package:fox/models/note.dart';
import 'package:fox/services/export/markdown_codec.dart';
import 'package:share_plus/share_plus.dart';

enum NoteExportFormat {
  markdown,
  plainText,
  html;

  String get extension => switch (this) {
        NoteExportFormat.markdown => 'md',
        NoteExportFormat.plainText => 'txt',
        NoteExportFormat.html => 'html',
      };

  String get mimeType => switch (this) {
        NoteExportFormat.markdown => 'text/markdown',
        NoteExportFormat.plainText => 'text/plain',
        NoteExportFormat.html => 'text/html',
      };
}

/// Renders a note in [format]. The conversion is pure so it can be reused by
/// the import path and unit tested without a platform channel.
String exportNote(Note note, NoteExportFormat format) {
  return switch (format) {
    NoteExportFormat.markdown => _noteToMarkdown(note),
    NoteExportFormat.plainText => _noteToPlainText(note),
    NoteExportFormat.html => _noteToHtml(note),
  };
}

/// Filename safe on Android and iOS, derived from the note title.
String noteExportFileName(String title, NoteExportFormat format) {
  var base = title
      .trim()
      .replaceAll(RegExp(r'[\x00-\x1F<>:"/\\|?*]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'[. ]+$'), '');
  if (base.isEmpty) base = 'note';
  final runes = base.runes.toList();
  if (runes.length > 80) {
    base = String.fromCharCodes(runes.take(80))
        .trim()
        .replaceAll(RegExp(r'[. ]+$'), '');
  }
  return '$base.${format.extension}';
}

/// Opens the platform share sheet with the note rendered as a file.
Future<void> shareNote(
  Note note,
  NoteExportFormat format, {
  Rect? sharePositionOrigin,
}) async {
  final content = exportNote(note, format);
  final fileName = noteExportFileName(note.title, format);
  final subject = note.title.trim().isEmpty ? null : note.title.trim();

  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          utf8.encode(content),
          mimeType: format.mimeType,
        ),
      ],
      fileNameOverrides: [fileName],
      subject: subject,
      text: subject,
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

String _noteToPlainText(Note note) {
  final parts = <String>[
    if (note.title.trim().isNotEmpty) note.title.trim(),
    if (note.plainText.trim().isNotEmpty) note.plainText.trim(),
  ];
  return parts.join('\n\n');
}

// One markdown dialect for the app: the same writer the vault export uses.
String _noteToMarkdown(Note note) =>
    MarkdownCodec.noteToMarkdown(note).trimRight();

String _noteToHtml(Note note) {
  final body = _HtmlBody();
  final lines = _linesFrom(note);
  if (lines.isEmpty) {
    // A note whose content is not Delta JSON stores plain text in `content`.
    final fallback = note.contentStatus == NoteContentStatus.unparseable
        ? note.content
        : note.plainText;
    for (final text in fallback.split('\n')) {
      lines.add(_ExportLine()..addText(text, const {}));
    }
  }
  lines.forEach(body.add);
  final title = _escapeHtml(note.title.trim().isEmpty ? 'Note' : note.title);
  return '<!DOCTYPE html>\n'
      '<html>\n<head>\n<meta charset="utf-8">\n<title>$title</title>\n</head>\n'
      '<body>\n'
      '${note.title.trim().isNotEmpty ? '<h1>$title</h1>\n' : ''}'
      '${body.close()}</body>\n</html>';
}

/// Accumulates the HTML body, keeping list and code-block runs open while
/// consecutive lines belong to them.
class _HtmlBody {
  final StringBuffer _out = StringBuffer();
  String _openList = '';
  bool _checklist = false;
  bool _inCode = false;

  void add(_ExportLine line) {
    if (line.block['code-block'] == true) {
      _addCode(line);
      return;
    }
    _closeCode();
    final list = line.block['list'];
    if (list is String) {
      _addListItem(line, list);
    } else {
      _addBlock(line);
    }
  }

  /// Ends any open list or code block and returns the body so far.
  String close() {
    _closeCode();
    _closeList();
    return _out.toString();
  }

  void _addCode(_ExportLine line) {
    _closeList();
    if (!_inCode) {
      _out.writeln('<pre><code>');
      _inCode = true;
    }
    _out.writeln(_escapeHtml(_plainLine(line)));
  }

  void _addListItem(_ExportLine line, String list) {
    _closeCode();
    if (list == 'ordered') {
      _openListTag('ol');
      _out.writeln('<li>${_htmlInline(line)}</li>');
      return;
    }
    _openListTag('ul', checklist: list != 'bullet');
    final checkbox = switch (list) {
      'checked' => '<input type="checkbox" disabled checked> ',
      'unchecked' => '<input type="checkbox" disabled> ',
      _ => '',
    };
    _out.writeln('<li>$checkbox${_htmlInline(line)}</li>');
  }

  void _addBlock(_ExportLine line) {
    _closeList();
    final text = _htmlInline(line);
    final header = line.block['header'];
    if (header is int) {
      final level = header.clamp(1, 6);
      _out.writeln('<h$level>$text</h$level>');
    } else if (line.block['blockquote'] == true) {
      _out.writeln('<blockquote>$text</blockquote>');
    } else if (text.isNotEmpty) {
      _out.writeln('<p>$text</p>');
    }
  }

  void _openListTag(String tag, {bool checklist = false}) {
    if (_openList == tag && _checklist == checklist) return;
    _closeList();
    final attribute = checklist ? ' class="checklist"' : '';
    _out.writeln('<$tag$attribute>');
    _openList = tag;
    _checklist = checklist;
  }

  void _closeList() {
    if (_openList.isEmpty) return;
    _out.writeln('</$_openList>');
    _openList = '';
    _checklist = false;
  }

  void _closeCode() {
    if (!_inCode) return;
    _out.writeln('</code></pre>');
    _inCode = false;
  }
}

String _plainLine(_ExportLine line) {
  return line.inlines.map((inline) {
    if (inline.embedType != null) return '[${inline.embedType}]';
    return inline.text;
  }).join();
}

String _htmlInline(_ExportLine line) {
  return line.inlines.map((inline) {
    final embedType = inline.embedType;
    if (embedType != null) {
      final type = _escapeHtml(embedType);
      final data = _escapeHtml(inline.embedData?.toString() ?? '');
      return switch (embedType) {
        // An image's data is a device-local path, meaningless in an exported file.
        'image' => '',
        'video' => '<a href="$data">video</a>',
        _ => '<span class="embed $type">$data</span>',
      };
    }
    var text = _escapeHtml(inline.text);
    final attrs = inline.attributes;
    if (attrs['code'] == true) text = '<code>$text</code>';
    if (attrs['bold'] == true) text = '<strong>$text</strong>';
    if (attrs['italic'] == true) text = '<em>$text</em>';
    if (attrs['strike'] == true) text = '<del>$text</del>';
    final link = attrs['link'];
    if (link is String && link.isNotEmpty) {
      text = '<a href="${_escapeHtml(link)}">$text</a>';
    }
    return text;
  }).join();
}

String _escapeHtml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

class _Inline {
  _Inline.text(this.text, this.attributes)
      : embedType = null,
        embedData = null;
  _Inline.embed(this.embedType, this.embedData, this.attributes) : text = '';

  final String text;
  final Map<String, dynamic> attributes;
  final String? embedType;
  final Object? embedData;
}

class _ExportLine {
  final List<_Inline> inlines = [];
  final Map<String, dynamic> block = {};

  void addText(String text, Map<String, dynamic> attrs) {
    if (text.isEmpty) return;
    inlines.add(_Inline.text(text, attrs));
  }

  void addEmbed(String type, Object? data, Map<String, dynamic> attrs) {
    inlines.add(_Inline.embed(type, data, attrs));
  }
}

const Set<String> _blockKeys = {'header', 'list', 'blockquote', 'code-block'};

List<_ExportLine> _linesFrom(Note note) {
  final lines = <_ExportLine>[];
  var current = _ExportLine();
  for (final op in _decodeOps(note.content).whereType<Map>()) {
    current = _consumeOp(op, current, lines);
  }
  if (current.inlines.isNotEmpty || current.block.isNotEmpty) {
    lines.add(current);
  }
  return lines;
}

/// Adds one Delta op to [current], closing a line at every newline.
_ExportLine _consumeOp(
  Map<dynamic, dynamic> op,
  _ExportLine current,
  List<_ExportLine> lines,
) {
  final attrs = (op['attributes'] as Map?)?.cast<String, dynamic>() ??
      const <String, dynamic>{};
  for (final key in _blockKeys) {
    if (attrs.containsKey(key)) current.block[key] = attrs[key];
  }

  final insert = op['insert'];
  if (insert is Map && insert.isNotEmpty) {
    current.addEmbed(insert.keys.first.toString(), insert.values.first, attrs);
    return current;
  }
  if (insert is! String) return current;

  final parts = insert.split('\n');
  var line = current;
  for (var i = 0; i < parts.length; i++) {
    line.addText(parts[i], attrs);
    if (i == parts.length - 1) continue;
    lines.add(line);
    line = _ExportLine();
  }
  return line;
}

/// Stored Delta JSON as ops. Malformed content renders as an empty note.
List<dynamic> _decodeOps(String content) {
  if (content.isEmpty) return const [];
  try {
    final decoded = jsonDecode(content);
    final ops = decoded is Map ? decoded['ops'] : decoded;
    return ops is List ? ops : const [];
  } catch (_) {
    return const [];
  }
}
