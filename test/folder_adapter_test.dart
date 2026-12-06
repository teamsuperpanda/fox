import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/folder_adapter.dart';
import 'package:hive_ce/hive.dart';

import 'test_helpers.dart';

void main() {
  group('FolderAdapter', () {
    late FolderAdapter adapter;
    late Directory hiveDir;

    setUp(() {
      adapter = FolderAdapter();
      hiveDir = createHiveTestDir();
    });

    tearDown(() async {
      await deleteHiveTestDir(hiveDir);
    });

    test('typeId is 4', () {
      expect(adapter.typeId, 4);
    });

    test('equality between identical adapters', () {
      final other = FolderAdapter();
      expect(adapter == other, isTrue);
    });

    test('hashCode is consistent with typeId', () {
      expect(adapter.hashCode, adapter.typeId.hashCode);
    });

    test('round-trip write and read preserves data', () async {
      Hive.init(hiveDir.path);
      if (!Hive.isAdapterRegistered(4)) {
        Hive.registerAdapter(FolderAdapter());
      }

      final box = await Hive.openBox('folder_adapter_test');
      final original = Folder(
        id: 'abc-123',
        name: 'My Folder',
        createdAt: DateTime(2025, 7, 4, 15, 30),
        parentId: 'parent-1',
      );

      await box.put('testFolder', original);

      // Read back via Hive low-level API
      final bytes = box.get('testFolder');
      // Hive returns the deserialized object directly
      expect(bytes, isA<Folder>());
      final restored = bytes as Folder;

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.createdAt, original.createdAt);
      expect(restored.parentId, 'parent-1');

      await box.close();
    });
  });
}
