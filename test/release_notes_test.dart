import 'package:flutter_test/flutter_test.dart';

import '../tool/release_notes.dart';

void main() {
  group('release tag validation', () {
    test('accepts a matching semver tag', () {
      expect(
        () => validateTag('v2.1.1', (version: '2.1.1', build: 20)),
        returnsNormally,
      );
    });

    test('rejects a build-number tag', () {
      expect(
        () => validateTag('v2.1.1+20', (version: '2.1.1', build: 20)),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a non-v tag', () {
      expect(
        () => validateTag('2.1.1', (version: '2.1.1', build: 20)),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a prerelease or suffixed tag', () {
      expect(
        () => validateTag('v2.1.1-rc1', (version: '2.1.1', build: 20)),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => validateTag('v2.1.1.1', (version: '2.1.1', build: 20)),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a tag that disagrees with pubspec', () {
      expect(
        () => validateTag('v2.1.0', (version: '2.1.1', build: 20)),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('pubspec version parsing', () {
    test('reads version and build number', () {
      final parsed = parsePubspecVersion('name: fox\nversion: 2.1.1+20\n');
      expect(parsed.version, '2.1.1');
      expect(parsed.build, 20);
    });

    test('requires a build number', () {
      expect(
        () => parsePubspecVersion('version: 2.1.1'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('release notes', () {
    test('loads locales and rejects notes longer than the Play limit', () {
      expect(
        loadReleaseNotes('[{"language":"en-US","text":"Hello"}]'),
        {'en-US': 'Hello'},
      );
      expect(
        () => loadReleaseNotes(
          '[{"language":"en-US","text":"${'x' * 501}"}]',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects empty or duplicate release notes', () {
      expect(
        () => loadReleaseNotes('[{"language":"en-US","text":"  "}]'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => loadReleaseNotes(
          '[{"language":"en-US","text":"One"},'
          '{"language":"en-US","text":"Two"}]',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('validates version, Play length and store locale coverage', () {
      final notes = {
        'en-US': "What's new in 3.0.0:\n• Note",
        'ar': 'الجديد في 3.0.0:\n• ملاحظة',
      };
      expect(
        () => validateStoreNotes(
          notes,
          version: '3.0.0',
          androidLocales: ['ar', 'en-US'],
          iosLocales: ['ar-SA', 'en-US'],
        ),
        returnsNormally,
      );
      expect(
        () => validateStoreNotes(notes, version: '3.1.0'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => validateStoreNotes(
          notes,
          version: '3.0.0',
          androidLocales: ['fr-FR'],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => validateStoreNotes(
          notes,
          version: '3.0.0',
          iosLocales: ['id-ID'],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => validateStoreNotes(const {}, version: '3.0.0'),
        throwsA(isA<FormatException>()),
      );
    });

    test('builds plain store copy from the newest changelog entry', () {
      const changelog = '''
# Changelog

## [3.1.0](https://example.com/compare/v3.0.0...v3.1.0) (2026-12-20)

### Features

* add reminders ([#87](https://example.com/87))

## [3.0.0](https://example.com/compare/v2.1.1...v3.0.0) (2026-12-01)

* old
''';
      final entry = latestChangelogEntry(changelog);
      expect(entry, contains('Features:'));
      expect(entry, contains('• add reminders (#87)'));
      expect(entry, isNot(contains('old')));
    });

    test('truncates generated store copy to the Play limit', () {
      final long = List.filled(60, '• a release note line').join('\n');
      final note = truncateStoreNote(long);
      expect(note.length, lessThanOrEqualTo(500));
      expect(note.endsWith('…'), isTrue);
    });

    test('maps release-note locales to iOS metadata folders', () {
      expect(iosLocaleFor('ar'), 'ar-SA');
      expect(iosLocaleFor('es-419'), 'es-MX');
      expect(iosLocaleFor('hi-IN'), 'hi');
      expect(iosLocaleFor('id'), 'id');
      expect(iosLocaleFor('it-IT'), 'it');
      expect(iosLocaleFor('ja-JP'), 'ja');
      expect(iosLocaleFor('ko-KR'), 'ko');
      expect(iosLocaleFor('pl-PL'), 'pl');
      expect(iosLocaleFor('ru-RU'), 'ru');
      expect(iosLocaleFor('sv-SE'), 'sv');
      expect(iosLocaleFor('tr-TR'), 'tr');
      expect(iosLocaleFor('vi'), 'vi');
      expect(iosLocaleFor('zh-CN'), 'zh-Hans');
      expect(iosLocaleFor('zh-TW'), 'zh-Hant');
      expect(iosLocaleFor('en-US'), 'en-US');
      expect(iosLocaleFor('pt-BR'), 'pt-BR');
    });
  });
}
