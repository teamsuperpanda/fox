import 'package:characters/characters.dart';
import 'package:fox/services/constants.dart';

/// Text items handed to Fox List by an OS share sheet.
class SharePayload {
  const SharePayload({required this.items});

  /// One entry per shared item, in the order the OS sent them.
  final List<String> items;

  /// The shared text with one item per line.
  String get body => items.join('\n');

  /// Reads the platform channel map. Anything malformed or blank is ignored,
  /// so an empty payload never opens an editor.
  static SharePayload? fromPlatform(Object? raw) {
    if (raw is! Map) return null;
    final rawItems = raw['items'];
    if (rawItems is! List) return null;
    final items = <String>[];
    for (final entry in rawItems) {
      if (entry is! String) continue;
      final normalized =
          entry.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
      if (normalized.isNotEmpty) items.add(normalized);
    }
    if (items.isEmpty) return null;
    return SharePayload(items: List.unmodifiable(items));
  }
}

/// The prefilled title and body for a shared note.
class ShareDraft {
  const ShareDraft({required this.title, required this.body});

  final String title;
  final String body;
}

/// Turns a [SharePayload] into the draft an editor opens with.
///
/// Every shared item stays in the body, one per line, URL included. The first
/// line of that body is the title, capped to the note title limit because the
/// editor refuses to save a longer title. Returns null when there is nothing
/// to capture.
ShareDraft? shareDraftFromPayload(
  SharePayload payload, {
  int maxTitleLength = AppConstants.maxTitleLength,
}) {
  final body = payload.body.trim();
  if (body.isEmpty) return null;
  final firstLine = body.split('\n').first.trim();
  if (firstLine.isEmpty) return null;
  final title = firstLine.characters.length > maxTitleLength
      ? firstLine.characters.take(maxTitleLength).toString()
      : firstLine;
  return ShareDraft(title: title, body: body);
}
