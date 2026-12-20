import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_codec.dart';
import 'package:fox/services/export/export_encryption.dart';
import 'package:fox/services/export/export_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/storage_usage.dart';
import 'package:fox/widgets/data_transfer_section.dart';

import 'test_helpers.dart';

class _StubExporter extends FoxExporter {
  _StubExporter(this.onExport);

  final Future<ExportResult> Function() onExport;

  String? passphrase;
  int calls = 0;

  @override
  Future<ExportResult> export({
    required List<Note> notes,
    required List<Folder> folders,
    required Settings settings,
    required Directory outputDirectory,
    String? passphrase,
    ValueChanged<ExportProgress>? onProgress,
  }) {
    this.passphrase = passphrase;
    calls++;
    return onExport();
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fox_transfer_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  testWidgets('exports and shares through injected dependencies', (
    tester,
  ) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    await controller.mutations.addOrUpdate(
      title: 'One',
      content: noteContent('hello'),
    );

    File? shared;
    final file = File('${tempDir.path}/fox-export.zip')
      ..writeAsBytesSync(<int>[]);
    final exporter = _StubExporter(
      () async => ExportResult(
        archive: file,
        noteCount: 1,
        folderCount: 0,
        bytes: Uint8List(0),
        encrypted: false,
      ),
    );

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              exporter: exporter,
              outputDirectoryProvider: () async => tempDir,
              shareFile: (f) async => shared = f,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Export all notes'));
    await tester.pumpAndSettle();

    expect(shared?.path, file.path);
    expect(find.text('Exported 1 note'), findsOneWidget);
  });

  testWidgets('still shares the zip when dismissed mid-export', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    await controller.mutations.addOrUpdate(
      title: 'One',
      content: noteContent('hello'),
    );

    final completer = Completer<ExportResult>();
    File? shared;
    final file = File('${tempDir.path}/fox-export.zip')
      ..writeAsBytesSync(<int>[]);
    final exporter = _StubExporter(() => completer.future);

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              exporter: exporter,
              outputDirectoryProvider: () async => tempDir,
              shareFile: (f) async => shared = f,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Export all notes'));
    await tester.pump();

    // The sheet closes before the export finishes.
    await tester.pumpWidget(buildTestApp(const Scaffold(body: SizedBox())));

    completer.complete(
      ExportResult(
        archive: file,
        noteCount: 1,
        folderCount: 0,
        bytes: Uint8List(0),
        encrypted: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(shared?.path, file.path);
  });

  testWidgets('reports a failed share separately from a written export', (
    tester,
  ) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    await controller.mutations.addOrUpdate(
      title: 'One',
      content: noteContent('hello'),
    );

    final file = File('${tempDir.path}/fox-export.zip')
      ..writeAsBytesSync(<int>[]);
    final exporter = _StubExporter(
      () async => ExportResult(
        archive: file,
        noteCount: 1,
        folderCount: 0,
        bytes: Uint8List(0),
        encrypted: false,
      ),
    );

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              exporter: exporter,
              outputDirectoryProvider: () async => tempDir,
              shareFile: (_) async => throw StateError('no share target'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Export all notes'));
    await tester.pumpAndSettle();

    expect(find.textContaining('sharing failed'), findsOneWidget);
    expect(find.textContaining('no share target'), findsOneWidget);
    expect(find.textContaining(file.path), findsOneWidget);
    expect(find.textContaining('A new export replaces'), findsOneWidget);
    expect(find.textContaining('Export failed'), findsNothing);
  });

  testWidgets('surfaces export failures in a dialog', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();

    final exporter = _StubExporter(
      () async => throw const ExportException('disk full'),
    );

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              exporter: exporter,
              outputDirectoryProvider: () async => tempDir,
              shareFile: (_) async {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Export all notes'));
    await tester.pumpAndSettle();

    expect(find.textContaining('disk full'), findsOneWidget);
  });

  testWidgets('shows storage usage across the boxes and attachments', (
    tester,
  ) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    await controller.mutations
        .addOrUpdate(title: 'One', content: noteContent());
    await controller.mutations
        .addOrUpdate(title: 'Two', content: noteContent());

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              storageUsage: () async => const StorageUsage(
                bytes: 3670016,
                attachments: 2,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Storage used'), findsOneWidget);
    expect(find.text('3.5 MB · 2 notes · 2 attachments'), findsOneWidget);
  });

  testWidgets('storage usage follows the notes as data changes', (
    tester,
  ) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              storageUsage: () async => const StorageUsage(
                bytes: 0,
                attachments: 0,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0 B · 0 notes · No attachments'), findsOneWidget);

    await controller.mutations
        .addOrUpdate(title: 'One', content: noteContent());
    await tester.pumpAndSettle();

    expect(find.text('0 B · 1 note · No attachments'), findsOneWidget);
  });

  testWidgets('reports storage usage as unavailable when the read fails', (
    tester,
  ) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              storageUsage: () async => throw StateError('unreadable box'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Storage used'), findsOneWidget);
    expect(find.text('Not available'), findsOneWidget);
  });

  testWidgets('imports a backup and reports the merge counts', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    final source = FoxExportArchive(
      exportedAt: DateTime.utc(2026),
      appVersion: '3.0.0+21',
      notes: [makeNote(id: 'note-1', title: 'Imported')],
      folders: const [],
      settings: Settings(themeMode: 'system'),
    ).encode();
    final file = File('${tempDir.path}/fox-backup.json')
      ..writeAsStringSync(source);

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              pickImportFile: () async => file,
              backupDirectoryProvider: () async => tempDir,
            ),
          ),
        ),
      ),
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('Import a Fox List backup'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(find.text('1 added, 0 updated, 0 skipped'), findsOneWidget);
    expect(controller.allNotes.single.title, 'Imported');
  });

  testWidgets('shows a readable error for a corrupt backup', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    final file = File('${tempDir.path}/broken.json')
      ..writeAsStringSync('{"format": "fox-backup",');

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              pickImportFile: () async => file,
              backupDirectoryProvider: () async => tempDir,
            ),
          ),
        ),
      ),
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('Import a Fox List backup'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('Import failed'), findsOneWidget);
    expect(controller.allNotes, isEmpty);
  });

  testWidgets('the encrypt switch asks for a passphrase before exporting', (
    tester,
  ) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    final file = File('${tempDir.path}/fox-export.foxenc')
      ..writeAsBytesSync(<int>[]);
    final exporter = _StubExporter(
      () async => ExportResult(
        archive: file,
        noteCount: 1,
        folderCount: 0,
        bytes: Uint8List(0),
        encrypted: true,
      ),
    );

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              exporter: exporter,
              outputDirectoryProvider: () async => tempDir,
              shareFile: (_) async {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Encrypt export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export all notes'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm passphrase'), findsOneWidget);
    expect(find.textContaining('no recovery'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'long enough');
    await tester.enterText(find.byType(TextFormField).at(1), 'long enough');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(exporter.passphrase, 'long enough');
    expect(find.text('Exported 1 note'), findsOneWidget);
  });

  testWidgets('cancelling the passphrase exports nothing', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    final exporter = _StubExporter(
      () async => throw StateError('export must not run'),
    );

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              exporter: exporter,
              outputDirectoryProvider: () async => tempDir,
              shareFile: (_) async {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Encrypt export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export all notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(exporter.calls, 0);
  });

  testWidgets('an encrypted import asks for its passphrase', (tester) async {
    final controller = NotesController(MemoryRepo());
    await controller.load();
    final container = await tester.runAsync(
      () => ExportEncryption.seal(
        utf8.encode(
          FoxExportArchive(
            exportedAt: DateTime.utc(2026),
            appVersion: '3.0.0+21',
            notes: [makeNote(id: 'note-1')],
            folders: const [],
            settings: Settings(themeMode: 'system'),
          ).encode(),
        ),
        'correct horse battery',
        iterations: 1000,
      ),
    );
    final file = File('${tempDir.path}/fox-export.foxenc')
      ..writeAsBytesSync(container!);

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: DataTransferSection(
              controller: controller,
              pickImportFile: () async => file,
              backupDirectoryProvider: () async => tempDir,
            ),
          ),
        ),
      ),
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('Import a Fox List backup'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(find.text('Open encrypted backup'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(controller.allNotes, isEmpty);
  });
}
