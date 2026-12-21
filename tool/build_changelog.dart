import 'dart:convert';
import 'dart:io';

import 'package:fox/models/changelog_entry.dart';

/// Generates the bundled in-app changelog from `CHANGELOG.md`.
///
///   dart run tool/build_changelog.dart          # write lib/services/changelog_data.dart
///   dart run tool/build_changelog.dart --check  # fail if stale or version missing
///
/// `CHANGELOG.md` is the curated source of truth. Release-please is configured
/// with `skip-changelog` so it bumps the version without replacing this copy.
/// The check also requires a non-empty section for the version in `pubspec.yaml`,
/// so a release PR without a changelog entry cannot merge once the CI job is a
/// required check.
Future<void> main(List<String> args) async {
  const changelogPath = 'CHANGELOG.md';
  const outputPath = 'lib/services/changelog_data.dart';
  final check = args.contains('--check');
  final changelogFile = File(changelogPath);
  if (!changelogFile.existsSync()) {
    stderr.writeln('$changelogPath is missing.');
    exitCode = 1;
    return;
  }
  final entries = parseChangelog(changelogFile.readAsStringSync());
  if (entries.isEmpty) {
    stderr.writeln('$changelogPath has no released entries.');
    exitCode = 1;
    return;
  }
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final version = parsePubspecVersion(pubspec);
  if (version == null) {
    stderr
        .writeln('pubspec.yaml has no version: MAJOR.MINOR.PATCH+BUILD line.');
    exitCode = 1;
    return;
  }
  final current = entries.where((entry) => entry.version == version).toList();
  final currentHasItems = current.isNotEmpty &&
      current.first.groups.any((group) => group.items.isNotEmpty);
  if (check && !currentHasItems) {
    stderr.writeln(
      'CHANGELOG.md has no non-empty entry for pubspec version $version. '
      'Add the curated changelog entry for this release before opening the release PR.',
    );
    exitCode = 1;
    return;
  }
  final generated = renderChangelogData(entries);
  final outputFile = File(outputPath);
  if (check) {
    final existing =
        outputFile.existsSync() ? outputFile.readAsStringSync() : '';
    if (existing != generated) {
      stderr.writeln(
        '$outputPath is out of date. Run `dart run tool/build_changelog.dart`.',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln(
        'Changelog OK: ${entries.length} entries, current version $version.');
    return;
  }
  outputFile.writeAsStringSync(generated);
  stdout.writeln('Wrote $outputPath (${entries.length} entries).');
}

String? parsePubspecVersion(String pubspec) {
  final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+[0-9]+\s*$',
          multiLine: true)
      .firstMatch(pubspec);
  return match?.group(1);
}

List<ChangelogEntry> parseChangelog(String markdown) {
  final entries = <ChangelogEntry>[];
  String? version;
  String? groupTitle;
  var groups = <ChangelogGroup>[];
  var items = <String>[];

  void closeGroup() {
    if (version == null || groupTitle == null || items.isEmpty) {
      items = <String>[];
      return;
    }
    groups.add(ChangelogGroup(title: groupTitle!, items: List.of(items)));
    items = <String>[];
  }

  void closeEntry() {
    closeGroup();
    if (version == null || groups.isEmpty) {
      groups = <ChangelogGroup>[];
      version = null;
      return;
    }
    entries.add(ChangelogEntry(version: version!, groups: groups));
    groups = <ChangelogGroup>[];
    version = null;
    groupTitle = null;
  }

  final versionPattern = RegExp(r'^##\s+\[?v?([0-9]+\.[0-9]+\.[0-9]+)');
  final groupPattern = RegExp(r'^###\s+(.+?)\s*$');
  final bulletPattern = RegExp(r'^\s*[-*]\s+(.+)$');
  for (final rawLine in const LineSplitter().convert(markdown)) {
    final line = rawLine.trimRight();
    final versionMatch = versionPattern.firstMatch(line);
    if (versionMatch != null) {
      closeEntry();
      version = versionMatch.group(1);
      groupTitle = null;
      continue;
    }
    if (line.startsWith('## ')) {
      closeEntry();
      version = null;
      groupTitle = null;
      continue;
    }
    if (version == null) continue;
    final groupMatch = groupPattern.firstMatch(line);
    if (groupMatch != null) {
      closeGroup();
      groupTitle = _friendlyGroup(groupMatch.group(1)!.trim());
      continue;
    }
    final bulletMatch = bulletPattern.firstMatch(line);
    if (bulletMatch != null) {
      final item = cleanItem(bulletMatch.group(1)!);
      if (item.isNotEmpty) {
        groupTitle ??= 'Changes';
        items.add(item);
      }
    }
  }
  closeEntry();
  return entries;
}

String _friendlyGroup(String title) => switch (title) {
      'Features' => 'Features',
      'Bug Fixes' => 'Bug fixes',
      'Performance Improvements' => 'Performance',
      _ => title,
    };

String cleanItem(String raw) {
  var text = raw
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]*\)'),
        (match) => match.group(1)!,
      )
      .trim();
  // Drop trailing release-please issue and commit references like (#123) or
  // (abc1234) after links have been reduced to plain text.
  text = text.replaceAll(RegExp(r'\s*\((?:#\d+|[0-9a-fA-F]{7,40})\)$'), '');
  return text.trim();
}

String renderChangelogData(List<ChangelogEntry> entries) {
  final buffer = StringBuffer()
    ..writeln('// GENERATED FILE - DO NOT EDIT BY HAND.')
    ..writeln('// Generated from CHANGELOG.md by '
        '`dart run tool/build_changelog.dart`.')
    ..writeln("import 'package:fox/models/changelog_entry.dart';")
    ..writeln()
    ..writeln('const List<ChangelogEntry> changelogEntries = [');
  for (final entry in entries) {
    buffer
      ..writeln('  ChangelogEntry(')
      ..writeln('    version: ${_dartString(entry.version)},')
      ..writeln('    groups: [');
    for (final group in entry.groups) {
      buffer
        ..writeln('      ChangelogGroup(')
        ..writeln('        title: ${_dartString(group.title)},')
        ..writeln('        items: [');
      for (final item in group.items) {
        buffer.writeln('          ${_dartString(item)},');
      }
      buffer
        ..writeln('        ],')
        ..writeln('      ),');
    }
    buffer
      ..writeln('    ],')
      ..writeln('  ),');
  }
  buffer.writeln('];');
  return buffer.toString();
}

String _dartString(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r');
  return "'$escaped'";
}
