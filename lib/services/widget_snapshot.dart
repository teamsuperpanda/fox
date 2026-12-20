import 'dart:convert';

import 'package:characters/characters.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';

/// Schema version written into every widget snapshot.
const int widgetSnapshotVersion = 1;

/// Strings the home-screen widgets render, localized by the app so the native
/// widget code never carries its own copy.
class WidgetSnapshotLabels {
  const WidgetSnapshotLabels({
    required this.quickCapture,
    required this.newNote,
    required this.recentNotes,
    required this.noNotes,
    required this.untitledNote,
    required this.hiddenTitles,
  });

  final String quickCapture;
  final String newNote;
  final String recentNotes;
  final String noNotes;
  final String untitledNote;
  final String hiddenTitles;

  static const WidgetSnapshotLabels empty = WidgetSnapshotLabels(
    quickCapture: '',
    newNote: '',
    recentNotes: '',
    noNotes: '',
    untitledNote: '',
    hiddenTitles: '',
  );

  Map<String, Object?> toJson() => {
        'quickCapture': quickCapture,
        'newNote': newNote,
        'recentNotes': recentNotes,
        'noNotes': noNotes,
        'untitledNote': untitledNote,
        'hiddenTitles': hiddenTitles,
      };

  static WidgetSnapshotLabels fromJson(Map<String, Object?> json) {
    return WidgetSnapshotLabels(
      quickCapture: json['quickCapture'] as String? ?? '',
      newNote: json['newNote'] as String? ?? '',
      recentNotes: json['recentNotes'] as String? ?? '',
      noNotes: json['noNotes'] as String? ?? '',
      untitledNote: json['untitledNote'] as String? ?? '',
      hiddenTitles: json['hiddenTitles'] as String? ?? '',
    );
  }
}

/// One note row in a widget. Only the id, truncated title, short plain-text
/// preview and colour cross the platform bridge; full content never does.
class WidgetSnapshotNote {
  const WidgetSnapshotNote({
    required this.id,
    required this.title,
    required this.preview,
    required this.pinned,
    this.color,
  });

  final String id;
  final String title;
  final String preview;
  final bool pinned;
  final String? color;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'preview': preview,
        'pinned': pinned,
        'color': color,
      };

  static WidgetSnapshotNote? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    return WidgetSnapshotNote(
      id: id,
      title: raw['title'] as String? ?? '',
      preview: raw['preview'] as String? ?? '',
      pinned: raw['pinned'] == true,
      color: raw['color'] as String?,
    );
  }
}

/// The small snapshot the native home-screen widgets read. No note body is
/// included, only derived previews, so the bridge stays cheap and private.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.version,
    required this.generatedAt,
    required this.accent,
    required this.redacted,
    required this.labels,
    required this.notes,
  });

  final int version;
  final int generatedAt;
  final String accent;

  /// True when titles and previews must stay hidden (app lock).
  final bool redacted;
  final WidgetSnapshotLabels labels;
  final List<WidgetSnapshotNote> notes;

  Map<String, Object?> toJson() => {
        'version': version,
        'generatedAt': generatedAt,
        'accent': accent,
        'redacted': redacted,
        'labels': labels.toJson(),
        'notes': [for (final note in notes) note.toJson()],
      };

  String encode() => jsonEncode(toJson());

  /// Parses a snapshot previously written by [encode], returning null for
  /// corrupt or unsupported payloads instead of throwing.
  static WidgetSnapshot? decode(String raw) {
    final decoded = _decodeJson(raw);
    if (decoded is! Map) return null;
    final version = decoded['version'];
    if (version is! int || version != widgetSnapshotVersion) return null;
    return WidgetSnapshot(
      version: version,
      generatedAt:
          decoded['generatedAt'] is int ? decoded['generatedAt'] as int : 0,
      accent: decoded['accent'] as String? ?? defaultAccentHex,
      redacted: decoded['redacted'] == true,
      labels: _labelsFromJson(decoded['labels']),
      notes: _notesFromJson(decoded['notes']),
    );
  }
}

Object? _decodeJson(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return null;
  }
}

WidgetSnapshotLabels _labelsFromJson(Object? raw) {
  if (raw is! Map) return WidgetSnapshotLabels.empty;
  return WidgetSnapshotLabels.fromJson({
    for (final entry in raw.entries) '${entry.key}': entry.value,
  });
}

List<WidgetSnapshotNote> _notesFromJson(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (WidgetSnapshotNote.fromJson(item) case final note?) note,
  ];
}

/// Default accent when no accent colour is stored (Sage green).
final String defaultAccentHex = colorToHex(accentColorOptions.first);

/// Builds the widget snapshot from the live notes.
///
/// Pinned notes come first, then the most recently updated notes, up to
/// [maxNotes]. With [redactTitles] set, titles and previews are emptied before
/// the snapshot leaves the app, so a locked library never writes note text to
/// shared widget storage.
WidgetSnapshot buildWidgetSnapshot({
  required List<Note> notes,
  required AppLocalizations l10n,
  String? accentColor,
  bool redactTitles = false,
  int maxNotes = 5,
  DateTime? now,
}) {
  final live = _orderedLiveNotes(notes);
  return WidgetSnapshot(
    version: widgetSnapshotVersion,
    generatedAt: (now ?? DateTime.now()).millisecondsSinceEpoch,
    accent: accentColor ?? defaultAccentHex,
    redacted: redactTitles,
    labels: _labelsFor(l10n),
    notes: [
      for (final note in live.take(maxNotes))
        _snapshotNote(note, redactTitles: redactTitles),
    ],
  );
}

List<Note> _orderedLiveNotes(List<Note> notes) {
  return notes
      .where((note) => note.deletedAt == null && note.archivedAt == null)
      .toList()
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final byDate = b.updatedAt.compareTo(a.updatedAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
}

WidgetSnapshotLabels _labelsFor(AppLocalizations l10n) {
  return WidgetSnapshotLabels(
    quickCapture: l10n.widgetQuickCapture,
    newNote: l10n.widgetNewNote,
    recentNotes: l10n.widgetRecentNotes,
    noNotes: l10n.widgetNoNotes,
    untitledNote: l10n.widgetUntitledNote,
    hiddenTitles: l10n.widgetHiddenTitles,
  );
}

WidgetSnapshotNote _snapshotNote(Note note, {required bool redactTitles}) {
  return WidgetSnapshotNote(
    id: note.id,
    title: redactTitles ? '' : _truncate(note.title.trim(), 80),
    preview: redactTitles ? '' : _preview(note.plainText),
    pinned: note.pinned,
    color: note.color,
  );
}

String _preview(String plainText) {
  final collapsed = plainText.replaceAll(RegExp(r'\s+'), ' ').trim();
  return _truncate(collapsed, 120);
}

String _truncate(String value, int maxChars) {
  if (value.characters.length <= maxChars) return value;
  return '${value.characters.take(maxChars).toString().trimRight()}...';
}
