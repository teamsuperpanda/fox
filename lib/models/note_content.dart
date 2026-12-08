import 'dart:convert';

/// Editor-independent note body.
///
/// [deltaJson] is the persisted Delta JSON string (unchanged on disk);
/// [plainText] is the extracted text used for previews and search.
class NoteContent {
  const NoteContent({
    required this.deltaJson,
    required this.plainText,
  });

  /// Empty content, used for new notes and unparseable stored payloads.
  const NoteContent.empty()
      : deltaJson = '',
        plainText = '';

  final String deltaJson;
  final String plainText;

  /// Whether the body holds anything the user can see.
  ///
  /// [plainText] drops the box glyph Quill emits for an embed, so an
  /// image-only note reads as empty there. Emptiness is therefore judged from
  /// the ops: any text or embed insert counts as content. A payload that
  /// cannot be decoded falls back to [plainText].
  bool get hasContent {
    try {
      final decoded = jsonDecode(deltaJson);
      final ops = decoded is Map ? decoded['ops'] : decoded;
      if (ops is List) {
        return ops.any((op) {
          final insert = op is Map ? op['insert'] : null;
          return insert is String ? insert.trim().isNotEmpty : insert != null;
        });
      }
    } catch (_) {
      // Fall through to the preview text for a payload we cannot read.
    }
    return plainText.trim().isNotEmpty;
  }
}
