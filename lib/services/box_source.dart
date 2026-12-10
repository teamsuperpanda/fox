import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/box_names.dart';
import 'package:hive_ce/hive.dart';

/// Access to the boxes `StorageService` has opened.
///
/// Feature code depends on this instead of the global Hive registry: a box that
/// is not open reads as null, and a test can inject a source without Hive.
abstract class BoxSource {
  /// The open notes box, or null when it is closed.
  Box<Note>? get notes;

  /// The open folders box, or null when it is closed.
  Box<Folder>? get folders;

  /// The open settings box, or null when it is closed.
  Box<Settings>? get settings;
}

/// The real boxes, looked up in Hive's registry.
class HiveBoxSource implements BoxSource {
  const HiveBoxSource();

  @override
  Box<Note>? get notes => _open<Note>(BoxNames.notes);

  @override
  Box<Folder>? get folders => _open<Folder>(BoxNames.folders);

  @override
  Box<Settings>? get settings => _open<Settings>(BoxNames.settings);

  Box<T>? _open<T>(String name) {
    try {
      return Hive.isBoxOpen(name) ? Hive.box<T>(name) : null;
    } catch (_) {
      // Storage not ready or a box that failed to open: callers fall back.
      return null;
    }
  }
}
