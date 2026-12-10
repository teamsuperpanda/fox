import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/box_names.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/storage_service.dart';
import 'package:fox/services/storage_usage.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = createHiveTestDir();
    Hive.init(tempDir.path);
    StorageService.registerAdapters();
  });

  tearDown(() async {
    await deleteHiveTestDir(tempDir);
  });

  test('counts the data boxes and the attachment store', () async {
    final notes = await Hive.openBox<Note>(BoxNames.notes);
    await notes.put('1', makeNote(title: 'One'));
    await notes.flush();

    final attachments = Directory('${tempDir.path}/attachments')..createSync();
    File('${attachments.path}/one.jpg').writeAsBytesSync(List.filled(64, 0));

    final usage = await readStorageUsage(ImageStore(rootPath: tempDir.path));

    expect(usage.attachments, 1);
    expect(usage.bytes, greaterThan(64));
    expect(formatStorageBytes(usage.bytes), isNot('0 B'));
  });

  test('reads nothing while the boxes are closed', () async {
    final usage = await readStorageUsage(ImageStore(rootPath: tempDir.path));

    expect(usage.bytes, 0);
    expect(usage.attachments, 0);
  });

  test('formats sizes with the largest unit that fits', () {
    expect(formatStorageBytes(0), '0 B');
    expect(formatStorageBytes(512), '512 B');
    expect(formatStorageBytes(1536), '1.5 KB');
    expect(formatStorageBytes(3670016), '3.5 MB');
    expect(formatStorageBytes(12 * 1024 * 1024), '12 MB');
    expect(formatStorageBytes(2 * 1024 * 1024 * 1024), '2.0 GB');
  });
}
