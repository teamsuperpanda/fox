import 'dart:io';

import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/box_names.dart';
import 'package:fox/services/image_store.dart';
import 'package:hive_ce/hive.dart';

/// On-disk footprint of the stored data, for the Data settings section.
class StorageUsage {
  const StorageUsage({required this.bytes, required this.attachments});

  /// The note, folder and settings boxes plus every attachment file.
  final int bytes;

  /// Files in the attachment store.
  final int attachments;
}

/// Reads the sizes from disk rather than the in-memory state, so the figure
/// reflects what the boxes actually occupy. A box that is not open contributes
/// nothing, which keeps the readout working during startup and in tests.
Future<StorageUsage> readStorageUsage(ImageStore imageStore) async {
  final paths = [
    if (Hive.isBoxOpen(BoxNames.notes)) Hive.box<Note>(BoxNames.notes).path,
    if (Hive.isBoxOpen(BoxNames.folders))
      Hive.box<Folder>(BoxNames.folders).path,
    if (Hive.isBoxOpen(BoxNames.settings))
      Hive.box<Settings>(BoxNames.settings).path,
  ];
  var bytes = 0;
  for (final path in paths.nonNulls) {
    final file = File(path);
    if (file.existsSync()) bytes += await file.length();
  }
  final attachments = await imageStore.usage();
  return StorageUsage(
    bytes: bytes + attachments.bytes,
    attachments: attachments.count,
  );
}

/// Short size for a stored figure: "0 B", "512 KB", "3.5 MB", "1.2 GB".
String formatStorageBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final rounded = unit == 0 || value >= 10
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
  return '$rounded ${units[unit]}';
}
