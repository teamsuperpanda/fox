import 'dart:convert';
import 'dart:io';

/// Generates store changelogs from `release_notes.json`, validates store
/// metadata files and validates release tags and store copy.
///
///   dart run tool/release_notes.dart                          # write store files
///   dart run tool/release_notes.dart --check                  # validate copy and metadata
///   dart run tool/release_notes.dart --tag v2.1.1             # validate a tag
///   dart run tool/release_notes.dart --github-body body.md --prs prs.md
///
/// Play changelogs are written to
/// `android/fastlane/metadata/android/<locale>/changelogs/<build>.txt` and iOS
/// notes to `ios/fastlane/metadata/<locale>/release_notes.txt`. The language
/// codes come from `release_notes.json`; the build number comes from
/// `pubspec.yaml`. Listing copy lives beside them under each locale folder and
/// is validated for required files, length limits and em dashes.
Future<void> main(List<String> args) async {
  final root = _arg(args, '--root') ?? '.';
  final pubspecPath = _arg(args, '--pubspec') ?? '$root/pubspec.yaml';
  final notesPath = _arg(args, '--notes') ?? '$root/release_notes.json';
  final changelogPath = _arg(args, '--changelog') ?? '$root/CHANGELOG.md';
  final version = parsePubspecVersion(File(pubspecPath).readAsStringSync());
  final notes = loadReleaseNotes(File(notesPath).readAsStringSync());
  // release_notes.json is the localized override; en-US defaults to the
  // latest CHANGELOG.md entry when no explicit en-US copy is provided.
  if (!notes.containsKey('en-US')) {
    final changelog = File(changelogPath);
    if (changelog.existsSync()) {
      final generated = latestChangelogEntry(changelog.readAsStringSync());
      if (generated.isNotEmpty) {
        notes['en-US'] = truncateStoreNote(
          "What's new in ${version.version}:\n$generated",
        );
      }
    }
  }

  final tag = _arg(args, '--tag');
  if (tag != null) {
    validateTag(tag, version);
    stdout.writeln('Tag $tag matches pubspec version ${version.version}.');
    return;
  }

  final iosMetadata = Directory('$root/ios/fastlane/metadata');
  final androidMetadata = Directory('$root/android/fastlane/metadata/android');

  if (args.contains('--check')) {
    validateStoreNotes(
      notes,
      version: version.version,
      androidLocales: _storeLocales(androidMetadata),
      iosLocales: _storeLocales(iosMetadata),
    );
    validateIosMetadata(iosMetadata);
    validateAndroidMetadata(androidMetadata);
    stdout.writeln(
      'Release notes OK: ${notes.length} locales for '
      '${version.version}+${version.build}.',
    );
    return;
  }

  validateStoreNotes(
    notes,
    version: version.version,
  );
  // release_notes.txt files are regenerated below, so only the static listing
  // copy is required before writing.
  validateIosMetadata(iosMetadata, requireReleaseNotes: false);
  validateAndroidMetadata(androidMetadata);

  var written = 0;
  for (final entry in notes.entries) {
    final androidFile = File(
      '$root/android/fastlane/metadata/android/${entry.key}/changelogs/'
      '${version.build}.txt',
    )..createSync(recursive: true);
    androidFile.writeAsStringSync('${entry.value}\n');
    written++;

    final iosFile = File(
      '$root/ios/fastlane/metadata/${iosLocaleFor(entry.key)}/'
      'release_notes.txt',
    )..createSync(recursive: true);
    iosFile.writeAsStringSync('${entry.value}\n');
    written++;
  }
  stdout.writeln(
    'Wrote $written changelog files for ${version.version}+${version.build} '
    '(${notes.length} locales).',
  );

  final githubBody = _arg(args, '--github-body');
  if (githubBody != null) {
    final buffer = StringBuffer()
      ..writeln(notes['en-US'] ?? notes.values.first)
      ..writeln();
    final prs = _arg(args, '--prs');
    if (prs != null && File(prs).existsSync()) {
      final list = File(prs).readAsStringSync().trim();
      if (list.isNotEmpty) {
        buffer
          ..writeln('## Merged PRs')
          ..writeln()
          ..writeln(list)
          ..writeln();
      }
    }
    File(githubBody).writeAsStringSync(buffer.toString());
    stdout.writeln('GitHub release body written to $githubBody.');
  }
}

/// Parses `version: 2.1.1+20` from pubspec.yaml.
({String version, int build}) parsePubspecVersion(String pubspec) {
  final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$',
          multiLine: true)
      .firstMatch(pubspec);
  if (match == null) {
    throw const FormatException(
      'pubspec.yaml must set version: MAJOR.MINOR.PATCH+BUILD',
    );
  }
  return (version: match.group(1)!, build: int.parse(match.group(2)!));
}

/// Rejects anything that is not `vMAJOR.MINOR.PATCH` matching pubspec.
void validateTag(String tag, ({String version, int build}) pubspecVersion) {
  final match = RegExp(r'^v([0-9]+\.[0-9]+\.[0-9]+)$').firstMatch(tag);
  if (match == null) {
    throw FormatException(
      'Tag "$tag" is invalid. Use vMAJOR.MINOR.PATCH, for example '
      'v${pubspecVersion.version}. The build number lives in pubspec.yaml.',
    );
  }
  if (match.group(1) != pubspecVersion.version) {
    throw FormatException(
      'Tag "$tag" does not match pubspec version ${pubspecVersion.version}. '
      'Bump pubspec.yaml or retag.',
    );
  }
}

/// Loads `[{"language": "...", "text": "..."}]` into a locale map.
Map<String, String> loadReleaseNotes(String json) {
  final decoded = jsonDecode(json) as List<dynamic>;
  final notes = <String, String>{};
  for (final entry in decoded.cast<Map<String, dynamic>>()) {
    final language = entry['language'] as String;
    final text = entry['text'] as String;
    if (notes.containsKey(language)) {
      throw FormatException('release note for $language is duplicated.');
    }
    if (text.trim().isEmpty) {
      throw FormatException('release note for $language is empty.');
    }
    if (text.length > 500) {
      throw FormatException(
        'release note for $language is ${text.length} characters; '
        'Play allows 500.',
      );
    }
    notes[language] = text;
  }
  return notes;
}

/// Checks store copy before it is written or uploaded.
///
/// Every note must fit the Play limit and mention [version], so a release that
/// bumps the app version cannot ship last release's notes. When store locale
/// folders are present, every one of them must have copy.
void validateStoreNotes(
  Map<String, String> notes, {
  required String version,
  Iterable<String> androidLocales = const [],
  Iterable<String> iosLocales = const [],
}) {
  if (notes.isEmpty) {
    throw const FormatException('No store release notes are configured.');
  }
  for (final entry in notes.entries) {
    if (entry.value.length > 500) {
      throw FormatException(
        'release note for ${entry.key} is ${entry.value.length} characters; '
        'Play allows 500.',
      );
    }
    if (!entry.value.contains(version)) {
      throw FormatException(
        'release note for ${entry.key} does not mention $version. '
        'Update release_notes.json for this release.',
      );
    }
  }
  for (final locale in androidLocales) {
    if (!notes.containsKey(locale)) {
      throw FormatException(
        'Android store locale "$locale" has no release note in '
        'release_notes.json.',
      );
    }
  }
  final iosCovered = notes.keys.map(iosLocaleFor).toSet();
  for (final locale in iosLocales) {
    if (!iosCovered.contains(locale)) {
      throw FormatException(
        'iOS store locale "$locale" has no release note in '
        'release_notes.json.',
      );
    }
  }
}

/// Validates every App Store metadata folder under [root].
///
/// Each locale folder must contain non-empty name, subtitle, description,
/// keywords, support URL and privacy URL files, plus release notes unless
/// [requireReleaseNotes] is false because they will be generated. Store copy
/// must fit App Store limits and must not use em dashes.
void validateIosMetadata(
  Directory root, {
  bool requireReleaseNotes = true,
}) {
  const emDash = '\u2014';
  final fields = <({String name, int? maxLength})>[
    (name: 'name.txt', maxLength: 30),
    (name: 'subtitle.txt', maxLength: 30),
    (name: 'description.txt', maxLength: 4000),
    (name: 'keywords.txt', maxLength: 100),
    (name: 'support_url.txt', maxLength: null),
    (name: 'privacy_url.txt', maxLength: null),
    if (requireReleaseNotes) (name: 'release_notes.txt', maxLength: 4000),
  ];
  for (final locale in _storeLocales(root)) {
    for (final field in fields) {
      _validateMetadataFile(
        '${root.path}/$locale/${field.name}',
        maxLength: field.maxLength,
        emDash: emDash,
      );
    }
  }
}

/// Validates every Google Play listing folder under [root].
///
/// Each locale folder must contain non-empty title, short description and full
/// description files within Play limits, with no em dashes.
void validateAndroidMetadata(Directory root) {
  const emDash = '\u2014';
  final fields = <({String name, int? maxLength})>[
    (name: 'title.txt', maxLength: 30),
    (name: 'short_description.txt', maxLength: 80),
    (name: 'full_description.txt', maxLength: 4000),
  ];
  for (final locale in _storeLocales(root)) {
    for (final field in fields) {
      _validateMetadataFile(
        '${root.path}/$locale/${field.name}',
        maxLength: field.maxLength,
        emDash: emDash,
      );
    }
  }
}

void _validateMetadataFile(
  String path, {
  required int? maxLength,
  required String emDash,
}) {
  final file = File(path);
  if (!file.existsSync()) {
    throw FormatException('Missing store metadata file: $path.');
  }
  final text = file.readAsStringSync().trim();
  if (text.isEmpty) {
    throw FormatException('Store metadata file is empty: $path.');
  }
  if (text.contains(emDash)) {
    throw FormatException(
      'Store metadata file contains an em dash (U+2014); use a hyphen, comma '
      'or parentheses instead: $path.',
    );
  }
  if (maxLength != null && text.length > maxLength) {
    throw FormatException(
      'Store metadata file is ${text.length} characters; limit is '
      '$maxLength: $path.',
    );
  }
}

Iterable<String> _storeLocales(Directory root) {
  if (!root.existsSync()) return const [];
  final names = root
      .listSync()
      .whereType<Directory>()
      .map((dir) => dir.path.replaceAll(r'\', '/').split('/').last)
      .toList()
    ..sort();
  return names;
}

/// Extracts the newest `## [version]` section of a release-please CHANGELOG
/// as plain store copy.
String latestChangelogEntry(String changelog) {
  final lines = changelog.split('\n');
  final start = lines.indexWhere((line) => line.startsWith('## '));
  if (start < 0) return '';
  var end = lines.indexWhere((line) => line.startsWith('## '), start + 1);
  if (end < 0) end = lines.length;
  final buffer = StringBuffer();
  for (var i = start + 1; i < end; i++) {
    var line = lines[i].trimRight();
    if (line.trim().isEmpty) continue;
    if (line.startsWith('### ')) {
      if (buffer.isNotEmpty) buffer.writeln();
      buffer.writeln('${line.substring(4).trim()}:');
      continue;
    }
    line = line.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^)]+\)'),
      (match) => match.group(1)!,
    );
    if (line.startsWith('* ')) {
      line = '• ${line.substring(2)}';
    }
    buffer.writeln(line);
  }
  return buffer.toString().trim();
}

/// Truncates generated store copy to the 500 character Play limit.
String truncateStoreNote(String text, {int maxLength = 500}) {
  if (text.length <= maxLength) return text;
  final cut = text.lastIndexOf('\n', maxLength - 1);
  final trimmed =
      (cut > 0 ? text.substring(0, cut) : text.substring(0, maxLength - 1))
          .trimRight();
  return '$trimmed…';
}

/// Maps Play locale codes from `release_notes.json` to App Store Connect
/// locale shortcodes.
String iosLocaleFor(String language) {
  const aliases = {
    'ar': 'ar-SA',
    'cs-CZ': 'cs',
    'da-DK': 'da',
    'es-419': 'es-MX',
    'fi-FI': 'fi',
    'hi-IN': 'hi',
    'hu-HU': 'hu',
    'it-IT': 'it',
    'iw-IL': 'he',
    'ja-JP': 'ja',
    'ko-KR': 'ko',
    'no-NO': 'no',
    'pl-PL': 'pl',
    'ro': 'ro',
    'ru-RU': 'ru',
    'sk': 'sk',
    'sv-SE': 'sv',
    'th': 'th',
    'tr-TR': 'tr',
    'uk': 'uk',
    'zh-CN': 'zh-Hans',
    'zh-TW': 'zh-Hant',
  };
  return aliases[language] ?? language;
}

String? _arg(List<String> args, String name) {
  final index = args.indexOf(name);
  if (index < 0 || index == args.length - 1) return null;
  return args[index + 1];
}
