import 'dart:convert';
import 'dart:io';

/// Generates store changelogs from `release_notes.json` and validates release
/// tags.
///
///   dart run tool/release_notes.dart                          # write store files
///   dart run tool/release_notes.dart --tag v2.1.1             # validate a tag
///   dart run tool/release_notes.dart --github-body body.md --prs prs.md
///
/// Play changelogs are written to
/// `android/fastlane/metadata/android/<locale>/changelogs/<build>.txt` and iOS
/// notes to `ios/fastlane/metadata/<locale>/release_notes.txt`. The language
/// codes come from `release_notes.json`; the build number comes from
/// `pubspec.yaml`.
Future<void> main(List<String> args) async {
  final root = _arg(args, '--root') ?? '.';
  final pubspecPath = _arg(args, '--pubspec') ?? '$root/pubspec.yaml';
  final notesPath = _arg(args, '--notes') ?? '$root/release_notes.json';
  final changelogPath = _arg(args, '--changelog') ?? '$root/CHANGELOG.md';
  final version = parsePubspecVersion(File(pubspecPath).readAsStringSync());
  final notes = loadReleaseNotes(File(notesPath).readAsStringSync());
  // release_notes.json is the localized override; en-US defaults to the
  // latest CHANGELOG.md entry written by release-please.
  if (!notes.containsKey('en-US')) {
    final changelog = File(changelogPath);
    if (changelog.existsSync()) {
      final generated = latestChangelogEntry(changelog.readAsStringSync());
      if (generated.isNotEmpty) {
        notes['en-US'] = truncateStoreNote(generated);
      }
    }
  }

  final tag = _arg(args, '--tag');
  if (tag != null) {
    validateTag(tag, version);
    stdout.writeln('Tag $tag matches pubspec version ${version.version}.');
    return;
  }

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

/// iOS metadata uses a few region-qualified locale codes.
String iosLocaleFor(String language) {
  const aliases = {'ar': 'ar-SA', 'id': 'id-ID', 'vi': 'vi-VN'};
  return aliases[language] ?? language;
}

String? _arg(List<String> args, String name) {
  final index = args.indexOf(name);
  if (index < 0 || index == args.length - 1) return null;
  return args[index + 1];
}
