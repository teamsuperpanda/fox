import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/box_source.dart';

/// Best-effort JSON backup of whatever records are readable, used by the startup
/// failure screen: unreadable boxes or records are skipped rather than failing
/// the whole export.
class DataExport {
  DataExport._();

  static String buildBackup({BoxSource boxes = const HiveBoxSource()}) {
    final backup = <String, dynamic>{
      'app': 'fox',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'notes': _notes(boxes),
      'folders': _folders(boxes),
      'settings': _settings(boxes),
    };
    return const JsonEncoder.withIndent('  ').convert(backup);
  }

  static List<Map<String, Object?>> _notes(BoxSource boxes) {
    final box = boxes.notes;
    if (box == null) return const [];
    final notes = <Map<String, Object?>>[];
    for (final key in box.keys) {
      try {
        final note = box.get(key);
        if (note != null) notes.add(note.toMap());
      } catch (e) {
        debugPrint('DataExport: skipping unreadable note $key: $e');
      }
    }
    return notes;
  }

  static List<Map<String, Object?>> _folders(BoxSource boxes) {
    final box = boxes.folders;
    if (box == null) return const [];
    final folders = <Map<String, Object?>>[];
    for (final key in box.keys) {
      try {
        final folder = box.get(key);
        if (folder == null) continue;
        folders.add({
          'id': folder.id,
          'name': folder.name,
          'createdAt': folder.createdAt.millisecondsSinceEpoch,
          'parentId': folder.parentId,
        });
      } catch (e) {
        debugPrint('DataExport: skipping unreadable folder $key: $e');
      }
    }
    return folders;
  }

  static Map<String, Object?>? _settings(BoxSource boxes) {
    final box = boxes.settings;
    if (box == null) return null;
    if (box.isEmpty) return null;
    final Settings settings;
    try {
      settings = box.values.first;
    } catch (e) {
      debugPrint('DataExport: skipping unreadable settings: $e');
      return null;
    }
    return {
      // Legacy key kept at `system` so older builds read the backup unchanged.
      'themeMode': 'system',
      'locale': settings.locale,
      'showTags': settings.showTags,
      'showTagFilter': settings.showTagFilter,
      'showContent': settings.showContent,
      'alternatingColors': settings.alternatingColors,
      'fabAnimation': settings.fabAnimation,
      'hapticsEnabled': settings.hapticsEnabled,
      'sortBy': settings.sortBy,
      'accentColor': settings.accentColor,
      'density': settings.density,
      'standaloneTags': settings.standaloneTags,
    };
  }
}
