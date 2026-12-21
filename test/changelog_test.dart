import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/changelog.dart';

void main() {
  group('changelog entries', () {
    test('compareVersions orders major, minor and patch', () {
      expect(compareVersions('3.0.0', '2.9.9'), greaterThan(0));
      expect(compareVersions('3.0.0', '3.0.0'), 0);
      expect(compareVersions('3.0.1', '3.0.0+20'), greaterThan(0));
      expect(compareVersions('2.1.1+20', '2.1.1'), 0);
    });

    test('latestEntryFor falls back to the newest entry', () {
      expect(latestEntryFor('3.0.0').version, '3.0.0');
      expect(latestEntryFor('9.9.9').version, changelogEntries.first.version);
    });

    test('entriesUpTo includes entries up to the current version newest first',
        () {
      expect(entriesUpTo('3.0.0').map((entry) => entry.version), ['3.0.0']);
      expect(entriesUpTo('2.1.1'), isEmpty);
      expect(entriesUpTo('9.9.9').map((entry) => entry.version), ['3.0.0']);
    });
  });
}
