import 'package:fox/models/changelog_entry.dart';
import 'package:fox/services/changelog_data.dart';

export 'package:fox/models/changelog_entry.dart';
export 'package:fox/services/changelog_data.dart' show changelogEntries;

/// Parses `MAJOR.MINOR.PATCH` (ignoring any `+build`) into comparable parts.
List<int> _versionParts(String version) {
  final core = version.split('+').first.split('-').first;
  final bits = core.split('.').map(int.tryParse).toList();
  return [
    for (var i = 0; i < 3; i++)
      if (i < bits.length) bits[i] ?? 0 else 0
  ];
}

int compareVersions(String a, String b) {
  final pa = _versionParts(a);
  final pb = _versionParts(b);
  for (var i = 0; i < 3; i++) {
    final cmp = pa[i].compareTo(pb[i]);
    if (cmp != 0) return cmp;
  }
  return 0;
}

/// The entry for [version], or the newest known entry when the exact version
/// has no entry yet.
ChangelogEntry latestEntryFor(String version) {
  for (final entry in changelogEntries) {
    if (entry.version == version) return entry;
  }
  return changelogEntries.first;
}

/// Entries newer than [lastSeenVersion] up to and including [currentVersion],
/// newest first. With no previous version only the current entry is returned.
List<ChangelogEntry> entriesSince(
    String? lastSeenVersion, String currentVersion) {
  final current = _versionParts(currentVersion);
  return changelogEntries.where((entry) {
    final parts = _versionParts(entry.version);
    if (_compareParts(parts, current) > 0) return false;
    if (lastSeenVersion == null) return entry.version == currentVersion;
    return compareVersions(entry.version, lastSeenVersion) > 0;
  }).toList();
}

int _compareParts(List<int> a, List<int> b) {
  for (var i = 0; i < 3; i++) {
    final cmp = a[i].compareTo(b[i]);
    if (cmp != 0) return cmp;
  }
  return 0;
}
