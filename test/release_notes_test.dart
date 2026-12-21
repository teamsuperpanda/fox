import 'dart:io';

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
      expect(iosLocaleFor('cs-CZ'), 'cs');
      expect(iosLocaleFor('da-DK'), 'da');
      expect(iosLocaleFor('es-419'), 'es-MX');
      expect(iosLocaleFor('fi-FI'), 'fi');
      expect(iosLocaleFor('hi-IN'), 'hi');
      expect(iosLocaleFor('hu-HU'), 'hu');
      expect(iosLocaleFor('id'), 'id');
      expect(iosLocaleFor('it-IT'), 'it');
      expect(iosLocaleFor('iw-IL'), 'he');
      expect(iosLocaleFor('ja-JP'), 'ja');
      expect(iosLocaleFor('ko-KR'), 'ko');
      expect(iosLocaleFor('no-NO'), 'no');
      expect(iosLocaleFor('pl-PL'), 'pl');
      expect(iosLocaleFor('ro'), 'ro');
      expect(iosLocaleFor('ru-RU'), 'ru');
      expect(iosLocaleFor('sk'), 'sk');
      expect(iosLocaleFor('sv-SE'), 'sv');
      expect(iosLocaleFor('th'), 'th');
      expect(iosLocaleFor('tr-TR'), 'tr');
      expect(iosLocaleFor('uk'), 'uk');
      expect(iosLocaleFor('vi'), 'vi');
      expect(iosLocaleFor('zh-CN'), 'zh-Hans');
      expect(iosLocaleFor('zh-TW'), 'zh-Hant');
      expect(iosLocaleFor('en-US'), 'en-US');
      expect(iosLocaleFor('pt-BR'), 'pt-BR');
    });
  });

  group('store metadata validation', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('fox_metadata_test');
    });

    tearDown(() {
      temp.deleteSync(recursive: true);
    });

    void writeIosLocale(String locale, {String overrides = ''}) {
      final dir = Directory('${temp.path}/ios/$locale')
        ..createSync(recursive: true);
      final files = {
        'name.txt': 'Fox List',
        'subtitle.txt': 'Local notes',
        'description.txt': 'A local-first notes app.',
        'keywords.txt': 'notes,list',
        'support_url.txt': 'https://example.com/support/',
        'privacy_url.txt': 'https://example.com/privacy/',
        'release_notes.txt': "What's new in 3.0.0",
      };
      for (final entry in files.entries) {
        if (overrides == entry.key) continue;
        File('${dir.path}/${entry.key}').writeAsStringSync(entry.value);
      }
    }

    test('accepts complete iOS metadata', () {
      writeIosLocale('en-US');
      writeIosLocale('cs');
      expect(
        () => validateIosMetadata(Directory('${temp.path}/ios')),
        returnsNormally,
      );
      expect(
        () => validateIosMetadata(
          Directory('${temp.path}/ios'),
          requireReleaseNotes: false,
        ),
        returnsNormally,
      );
    });

    test('rejects missing iOS metadata files', () {
      writeIosLocale('en-US', overrides: 'keywords.txt');
      expect(
        () => validateIosMetadata(Directory('${temp.path}/ios')),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects missing iOS release notes unless generating', () {
      writeIosLocale('en-US', overrides: 'release_notes.txt');
      final root = Directory('${temp.path}/ios');
      expect(
        () => validateIosMetadata(root),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => validateIosMetadata(root, requireReleaseNotes: false),
        returnsNormally,
      );
    });

    test('rejects iOS metadata over App Store limits', () {
      writeIosLocale('en-US', overrides: 'name.txt');
      File('${temp.path}/ios/en-US/name.txt').writeAsStringSync('x' * 31);
      expect(
        () => validateIosMetadata(Directory('${temp.path}/ios')),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects em dashes in store metadata', () {
      writeIosLocale('en-US');
      File('${temp.path}/ios/en-US/description.txt')
          .writeAsStringSync('Local notes \u2014 no cloud.');
      expect(
        () => validateIosMetadata(Directory('${temp.path}/ios')),
        throwsA(isA<FormatException>()),
      );
    });

    test('accepts complete Play metadata', () {
      final dir = Directory('${temp.path}/android/en-US')
        ..createSync(recursive: true);
      File('${dir.path}/title.txt').writeAsStringSync('Fox List');
      File('${dir.path}/short_description.txt')
          .writeAsStringSync('Local notes');
      File('${dir.path}/full_description.txt')
          .writeAsStringSync('A local-first notes app.');
      expect(
        () => validateAndroidMetadata(Directory('${temp.path}/android')),
        returnsNormally,
      );
    });

    test('rejects missing, over-limit and em-dash Play metadata', () {
      final root = Directory('${temp.path}/android');
      final dir = Directory('${root.path}/en-US')..createSync(recursive: true);
      final title = File('${dir.path}/title.txt')
        ..writeAsStringSync('Fox List');
      final short = File('${dir.path}/short_description.txt')
        ..writeAsStringSync('Local notes');
      final full = File('${dir.path}/full_description.txt')
        ..writeAsStringSync('A local-first notes app.');

      full.deleteSync();
      expect(
        () => validateAndroidMetadata(root),
        throwsA(isA<FormatException>()),
      );

      full.writeAsStringSync('x' * 4001);
      expect(
        () => validateAndroidMetadata(root),
        throwsA(isA<FormatException>()),
      );

      full.writeAsStringSync('A local-first notes app.');
      short.writeAsStringSync('x' * 81);
      expect(
        () => validateAndroidMetadata(root),
        throwsA(isA<FormatException>()),
      );

      short.writeAsStringSync('Local notes');
      title.writeAsStringSync('Fox \u2014 List');
      expect(
        () => validateAndroidMetadata(root),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
