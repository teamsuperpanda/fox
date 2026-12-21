import 'dart:convert';

import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/settings.dart';

/// Thrown when an export envelope is unreadable or incompatible.
class ExportFormatException implements Exception {
  const ExportFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Versioned JSON envelope shared by export and import.
class FoxExportArchive {
  const FoxExportArchive({
    required this.exportedAt,
    required this.appVersion,
    required this.notes,
    required this.folders,
    required this.settings,
    this.schemaVersion = currentSchemaVersion,
  });

  /// Bump when the on-disk shape changes in a way older builds cannot read.
  /// v2 added note `archivedAt` and the `includeArchived` setting; a v1 backup
  /// still decodes with both defaulted.
  static const int currentSchemaVersion = 2;

  static const String formatId = 'fox-backup';

  static const String jsonFileName = 'fox-backup.json';

  final DateTime exportedAt;
  final String appVersion;
  final List<Note> notes;
  final List<Folder> folders;
  final Settings settings;
  final int schemaVersion;

  Map<String, Object?> toJson() {
    return {
      'format': formatId,
      'schemaVersion': schemaVersion,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'appVersion': appVersion,
      'manifest': {
        'notes': notes.length,
        'folders': folders.length,
        'settings': 1,
      },
      'notes': notes.map(noteToJson).toList(growable: false),
      'folders': folders.map(folderToJson).toList(growable: false),
      'settings': settingsToJson(settings),
    };
  }

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Parses and validates an envelope, failing with a readable message.
  static FoxExportArchive decode(String source) {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (e) {
      throw ExportFormatException('Not a valid JSON file: ${e.message}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ExportFormatException('Backup is not a JSON object.');
    }
    return fromJson(decoded);
  }

  static FoxExportArchive fromJson(Map<String, dynamic> json) {
    final version = _schemaVersion(json);
    final notes = _notesFromJson(json['notes']);
    final folders = _foldersFromJson(json['folders']);
    _verifyManifest(json['manifest'], notes.length, folders.length);
    final rawSettings = json['settings'];

    return FoxExportArchive(
      exportedAt: _parseDate(json['exportedAt'], 'exportedAt'),
      appVersion: _stringOr(json['appVersion'], 'unknown'),
      notes: notes,
      folders: folders,
      settings: rawSettings is Map<String, dynamic>
          ? _settingsFromJson(rawSettings)
          : Settings(),
      schemaVersion: version,
    );
  }

  static int _schemaVersion(Map<String, dynamic> json) {
    if (json['format'] != formatId) {
      throw const ExportFormatException(
        'This file is not a Fox List backup (missing "format": "fox-backup").',
      );
    }

    final version = json['schemaVersion'];
    if (version is! int) {
      throw const ExportFormatException('Backup has no numeric schemaVersion.');
    }
    if (version > currentSchemaVersion) {
      throw ExportFormatException(
        'Backup uses schema version $version but this version of Fox List only '
        'reads up to $currentSchemaVersion. Update Fox List and try again.',
      );
    }
    if (version < 1) {
      throw ExportFormatException(
          'Unsupported backup schema version $version.');
    }
    return version;
  }

  static List<Note> _notesFromJson(Object? rawNotes) {
    if (rawNotes is! List) {
      throw const ExportFormatException('Backup has no notes list.');
    }
    return <Note>[
      for (var i = 0; i < rawNotes.length; i++)
        _noteFromJson(rawNotes[i], 'notes[$i]'),
    ];
  }

  static List<Folder> _foldersFromJson(Object? rawFolders) {
    if (rawFolders is! List) {
      throw const ExportFormatException('Backup has no folders list.');
    }
    return <Folder>[
      for (var i = 0; i < rawFolders.length; i++)
        _folderFromJson(rawFolders[i], 'folders[$i]'),
    ];
  }

  /// A manifest that disagrees with the payload means a truncated export, and
  /// a missing one means it was stripped, so both are refused.
  static void _verifyManifest(
    Object? rawManifest,
    int noteCount,
    int folderCount,
  ) {
    if (rawManifest is! Map) {
      throw const ExportFormatException(
        'Backup has no manifest, so it cannot be checked for completeness.',
      );
    }
    final expectedNotes = rawManifest['notes'];
    final expectedFolders = rawManifest['folders'];
    if (expectedNotes is! int || expectedFolders is! int) {
      throw const ExportFormatException(
        'Backup manifest is missing its note or folder count.',
      );
    }
    if (expectedNotes != noteCount) {
      throw ExportFormatException(
        'Backup is incomplete: manifest lists $expectedNotes notes but '
        '$noteCount were found.',
      );
    }
    if (expectedFolders != folderCount) {
      throw ExportFormatException(
        'Backup is incomplete: manifest lists $expectedFolders folders but '
        '$folderCount were found.',
      );
    }
  }

  /// One entry per [Note.fieldNames], so a new model field cannot be dropped.
  static Map<String, Object?> noteToJson(Note note) {
    return {
      for (final field in Note.fieldNames) field: _noteField(note, field),
    };
  }

  static Map<String, Object?> folderToJson(Folder folder) {
    return {
      for (final field in Folder.fieldNames) field: _folderField(folder, field),
    };
  }

  static Object? _folderField(Folder folder, String field) {
    return switch (field) {
      'id' => folder.id,
      'name' => folder.name,
      'createdAt' => folder.createdAt.toUtc().toIso8601String(),
      'parentId' => folder.parentId,
      'icon' => folder.icon,
      'color' => folder.color,
      _ => throw StateError('Folder field "$field" has no export mapping'),
    };
  }

  static Map<String, Object?> settingsToJson(Settings settings) {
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
      'searchScope': settings.searchScope,
      'density': settings.density,
      'includeArchived': settings.includeArchived,
      'standaloneTags': settings.standaloneTags,
    };
  }

  static Note _noteFromJson(Object? value, String path) {
    if (value is! Map<String, dynamic>) {
      throw ExportFormatException('$path is not an object.');
    }
    final fields = <String, Object?>{
      for (final field in Note.fieldNames) field: value[field],
    };
    final id = fields['id'];
    if (id is! String || id.isEmpty) {
      throw ExportFormatException('$path has no id.');
    }
    return Note(
      id: id,
      title: _stringOr(fields['title'], ''),
      content: _stringOr(fields['content'], ''),
      pinned: fields['pinned'] == true,
      updatedAt: _parseDate(fields['updatedAt'], '$path.updatedAt'),
      tags: _stringList(fields['tags']),
      folderId: _optionalString(fields['folderId']),
      color: _optionalString(fields['color']),
      deletedAt: _optionalDate(fields['deletedAt'], '$path.deletedAt'),
      archivedAt: _optionalDate(fields['archivedAt'], '$path.archivedAt'),
      remindAt: _optionalDate(fields['remindAt'], '$path.remindAt'),
    );
  }

  static DateTime? _optionalDate(Object? value, String path) =>
      value is String ? _parseDate(value, path) : null;

  static Folder _folderFromJson(Object? value, String path) {
    if (value is! Map<String, dynamic>) {
      throw ExportFormatException('$path is not an object.');
    }
    final fields = <String, Object?>{
      for (final field in Folder.fieldNames) field: value[field],
    };
    final id = fields['id'];
    final name = fields['name'];
    if (id is! String || id.isEmpty) {
      throw ExportFormatException('$path has no id.');
    }
    if (name is! String || name.trim().isEmpty) {
      throw ExportFormatException('$path has no name.');
    }
    final parentId = fields['parentId'];
    final icon = fields['icon'];
    final color = fields['color'];
    return Folder(
      id: id,
      name: name,
      createdAt: _parseDate(fields['createdAt'], '$path.createdAt'),
      parentId: parentId is String ? parentId : null,
      icon: icon is String ? icon : null,
      color: color is String ? color : null,
    );
  }

  static Settings _settingsFromJson(Map<String, dynamic> value) {
    // A legacy `themeMode` key is ignored: the theme is session-only now.
    return Settings(
      locale: value['locale'] is String ? value['locale'] as String : null,
      showTags: value['showTags'] != false,
      showTagFilter: value['showTagFilter'] != false,
      showContent: value['showContent'] != false,
      alternatingColors: value['alternatingColors'] == true,
      fabAnimation: value['fabAnimation'] != false,
      hapticsEnabled: value['hapticsEnabled'] != false,
      sortBy:
          value['sortBy'] is String ? value['sortBy'] as String : 'dateDesc',
      accentColor: value['accentColor'] is String
          ? value['accentColor'] as String
          : null,
      searchScope: value['searchScope'] is String
          ? value['searchScope'] as String
          : 'all',
      density: value['density'] == Settings.compact
          ? Settings.compact
          : Settings.comfortable,
      includeArchived: value['includeArchived'] == true,
      standaloneTags: _stringList(value['standaloneTags']),
    );
  }

  static String _stringOr(Object? value, String fallback) =>
      value is String ? value : fallback;

  static DateTime _parseDate(Object? value, String path) {
    if (value is! String) {
      throw ExportFormatException('$path is not an ISO-8601 date string.');
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      throw ExportFormatException('$path is not a valid date: "$value".');
    }
    return parsed;
  }
}

String? _optionalString(Object? value) => value is String ? value : null;

List<String> _stringList(Object? value) => value is List
    ? value.whereType<String>().toList(growable: false)
    : const [];

Object? _noteField(Note note, String field) {
  return switch (field) {
    'id' => note.id,
    'title' => note.title,
    'content' => note.content,
    'pinned' => note.pinned,
    'updatedAt' => note.updatedAt.toUtc().toIso8601String(),
    'tags' => note.tags,
    'folderId' => note.folderId,
    'color' => note.color,
    'deletedAt' => note.deletedAt?.toUtc().toIso8601String(),
    'archivedAt' => note.archivedAt?.toUtc().toIso8601String(),
    'remindAt' => note.remindAt?.toUtc().toIso8601String(),
    _ => throw StateError('Note field "$field" has no export mapping'),
  };
}
