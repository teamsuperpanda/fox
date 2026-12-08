import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/box_names.dart';
import 'package:hive_ce/hive.dart';

/// Builds a best-effort JSON backup of whatever records are currently readable.
///
/// Used by the startup failure screen so a user who cannot start the app still
/// has a way to get their notes out. Unreadable or unopened boxes are skipped,
/// and so is a single record that cannot be decoded, rather than failing the
/// whole export.
class DataExport {
  DataExport._();

  static String buildBackup() {
    final backup = <String, dynamic>{
      'app': 'fox',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'notes': _notes(),
      'folders': _folders(),
      'settings': _settings(),
    };
    return const JsonEncoder.withIndent('  ').convert(backup);
  }

  static List<Map<String, Object?>> _notes() {
    if (!Hive.isBoxOpen(BoxNames.notes)) return const [];
    final box = Hive.box<Note>(BoxNames.notes);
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

  static List<Map<String, Object?>> _folders() {
    if (!Hive.isBoxOpen(BoxNames.folders)) return const [];
    final box = Hive.box<Folder>(BoxNames.folders);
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

  static Map<String, Object?>? _settings() {
    if (!Hive.isBoxOpen(BoxNames.settings)) return null;
    final box = Hive.box<Settings>(BoxNames.settings);
    if (box.isEmpty) return null;
    final Settings settings;
    try {
      settings = box.values.first;
    } catch (e) {
      debugPrint('DataExport: skipping unreadable settings: $e');
      return null;
    }
    return {
      'themeMode': settings.themeMode,
      'locale': settings.locale,
      'showTags': settings.showTags,
      'showContent': settings.showContent,
      'alternatingColors': settings.alternatingColors,
      'fabAnimation': settings.fabAnimation,
      'sortBy': settings.sortBy,
      'accentColor': settings.accentColor,
    };
  }
}
