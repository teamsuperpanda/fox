import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_content.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/models/settings_adapter.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/box_names.dart';
import 'package:fox/services/box_source.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

/// A [BoxSource] with every box closed, so a test can exercise fallback
/// behaviour without opening Hive.
class ClosedBoxSource implements BoxSource {
  const ClosedBoxSource();

  @override
  Box<Note>? get notes => null;

  @override
  Box<Folder>? get folders => null;

  @override
  Box<Settings>? get settings => null;
}

/// Persists normally until [failFolderWrites] is set, so a test can make only
/// the next folder-filter write fail.
class ArmableSettingsService extends SettingsService {
  bool failFolderWrites = false;

  @override
  Future<void> setSelectedFolderId(String? value) {
    if (failFolderWrites) {
      return Future.error(StateError('write failed'));
    }
    return super.setSelectedFolderId(value);
  }
}

Widget buildTestApp(
  Widget child, {
  ThemeMode themeMode = ThemeMode.system,
  Locale? locale,
  ThemeData? theme,
  ThemeProvider? themeProvider,
  LocaleProvider? localeProvider,
  TextScaler? textScaler,
  bool? disableAnimations,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: themeProvider ?? ThemeProvider()),
      ChangeNotifierProvider.value(value: localeProvider ?? LocaleProvider()),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: [
        ...AppLocalizations.supportedLocales,
        ...FlutterQuillLocalizations.supportedLocales,
      ],
      locale: locale,
      themeMode: themeMode,
      theme: theme,
      builder: textScaler == null && disableAnimations == null
          ? null
          : (context, appChild) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: textScaler,
                  disableAnimations: disableAnimations,
                ),
                child: appChild!,
              ),
      home: child,
    ),
  );
}

/// Collects every non-empty semantics label in the subtree of [root].
///
/// Requires `tester.ensureSemantics()` to have been called.
List<String> collectSemanticsLabels(WidgetTester tester, Finder root) {
  final labels = <String>[];
  void visit(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    node.visitChildren((SemanticsNode child) {
      visit(child);
      return true;
    });
  }

  visit(tester.getSemantics(root));
  return labels;
}

/// Creates a throwaway directory for a Hive test database.
///
/// Fixtures live in the system temp directory, never in the repository, so a
/// test run can never modify or delete tracked files.
Directory createHiveTestDir() =>
    Directory.systemTemp.createTempSync('fox_hive_test_');

/// Closes Hive, deletes its data from disk and removes [dir].
///
/// Only the directory this helper created is removed.
Future<void> deleteHiveTestDir(Directory? dir) async {
  await Hive.close();
  await Hive.deleteFromDisk();
  if (dir != null && dir.existsSync()) {
    await dir.delete(recursive: true);
  }
}

/// Opens the settings box in a fresh temp directory for [hiveTestTeardown].
Future<void> hiveTestSetup() async {
  hiveTestDir = createHiveTestDir();
  Hive.init(hiveTestDir!.path);
  if (!Hive.isAdapterRegistered(2)) {
    Hive.registerAdapter(SettingsAdapter());
  }
  await Hive.openBox<Settings>(BoxNames.settings);
  await Hive.box<Settings>(BoxNames.settings).clear();
}

/// The temp directory created by the most recent [hiveTestSetup].
Directory? hiveTestDir;

Future<void> hiveTestTeardown() async {
  await deleteHiveTestDir(hiveTestDir);
  hiveTestDir = null;
}

Note makeNote({
  String id = '1',
  String title = 'Test Note',
  String content = '{}',
  bool pinned = false,
  DateTime? updatedAt,
  List<String> tags = const [],
  String? folderId,
  String? color,
  DateTime? deletedAt,
  DateTime? archivedAt,
  DateTime? remindAt,
}) {
  return Note(
    id: id,
    title: title,
    content: content,
    pinned: pinned,
    updatedAt: updatedAt ?? DateTime.now(),
    tags: tags,
    folderId: folderId,
    color: color,
    deletedAt: deletedAt,
    archivedAt: archivedAt,
    remindAt: remindAt,
  );
}

/// Wraps an editor document as stored note content.
NoteContent contentOf(Document document) =>
    const NoteContentCodec().fromDocument(document);

/// Builds note content from plain [text], or empty content when omitted.
NoteContent noteContent([String text = '']) => text.isEmpty
    ? contentOf(Document())
    : contentOf(Document.fromJson([
        {'insert': '$text\n'},
      ]));

class MemoryRepo implements NoteAndFolderRepository {
  final List<Note> _data = [];
  final List<Folder> _folders = [];
  bool _inited = false;

  int unreadable = 0;

  @override
  int get unreadableRecords => unreadable;

  @override
  Future<void> init() async {
    _inited = true;
  }

  @override
  Future<void> delete(String id) async {
    _data.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<Note>> getAll() async {
    if (!_inited) throw StateError('init not called');
    return List.unmodifiable(_data);
  }

  @override
  Future<void> upsert(Note note) async {
    _data.removeWhere((e) => e.id == note.id);
    _data.add(note);
  }

  @override
  Future<void> upsertAll(List<Note> notes) async {
    for (final note in notes) {
      _data.removeWhere((e) => e.id == note.id);
      _data.add(note);
    }
  }

  @override
  Future<List<Folder>> getAllFolders() async => List.unmodifiable(_folders);

  @override
  Future<void> upsertFolder(Folder folder) async {
    _folders.removeWhere((f) => f.id == folder.id);
    _folders.add(folder);
  }

  @override
  Future<void> deleteFolder(String id) async {
    _folders.removeWhere((f) => f.id == id);
  }
}

class MockRepository implements NoteAndFolderRepository {
  final List<Note> notes = [];
  final List<Folder> folders = [];

  @override
  int get unreadableRecords => 0;

  @override
  Future<void> init() async {}

  @override
  Future<void> upsert(Note note) async {
    final index = notes.indexWhere((n) => n.id == note.id);
    if (index >= 0) {
      notes[index] = note;
    } else {
      notes.add(note);
    }
  }

  @override
  Future<void> upsertAll(List<Note> notes) async {
    for (final note in notes) {
      final index = this.notes.indexWhere((n) => n.id == note.id);
      if (index >= 0) {
        this.notes[index] = note;
      } else {
        this.notes.add(note);
      }
    }
  }

  @override
  Future<void> delete(String id) async {
    notes.removeWhere((n) => n.id == id);
  }

  @override
  Future<List<Note>> getAll() async => List.unmodifiable(notes);

  @override
  Future<List<Folder>> getAllFolders() async => List.unmodifiable(folders);

  @override
  Future<void> upsertFolder(Folder folder) async {
    folders.removeWhere((f) => f.id == folder.id);
    folders.add(folder);
  }

  @override
  Future<void> deleteFolder(String id) async {
    folders.removeWhere((f) => f.id == id);
  }
}

/// The editor FAB's save tooltip (used for new and existing notes).
final Finder newNoteSaveButton = find.byTooltip('Save note');

/// Saves the open note by tapping its save FAB.
Future<void> tapNoteSave(WidgetTester tester) async {
  await tester.tap(newNoteSaveButton);
  await tester.pump();
}
