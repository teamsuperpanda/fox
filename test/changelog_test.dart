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

    test('entriesSince with no last version returns only the current entry',
        () {
      final entries = entriesSince(null, '3.0.0');
      expect(entries.map((entry) => entry.version), ['3.0.0']);
    });

    test('entriesSince skips versions already seen and future ones', () {
      expect(entriesSince('3.0.0', '3.0.0'), isEmpty);
      expect(entriesSince('2.1.1', '3.0.0').map((e) => e.version), ['3.0.0']);
      expect(entriesSince('2.1.1', '2.1.1'), isEmpty);
      expect(entriesSince('2.0.0', '2.1.1'), isEmpty);
    });
  });
}
