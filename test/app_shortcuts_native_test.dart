import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/deep_link_source.dart';
import 'package:fox/services/deep_links.dart';

void main() {
  const shortcutIds = ['new_note', 'search', 'pinned'];

  group('native app-icon shortcut definitions', () {
    test('Android shortcuts use the same ids and fox:// links as Dart', () {
      final xml =
          File('android/app/src/main/res/xml/shortcuts.xml').readAsStringSync();
      final strings = File('android/app/src/main/res/values/strings.xml')
          .readAsStringSync();

      for (final id in shortcutIds) {
        final link = foxShortcutLink(id);
        expect(link, isNotNull);
        expect(xml, contains('android:shortcutId="$id"'));
        expect(xml, contains('android:data="$link"'));
        expect(
          xml,
          contains('android:shortcutShortLabel="@string/shortcut_$id"'),
        );
        expect(
          xml,
          contains('android:shortcutLongLabel="@string/shortcut_${id}_long"'),
        );
        expect(strings, contains('<string name="shortcut_$id">'));
        expect(strings, contains('<string name="shortcut_${id}_long">'));
      }
    });

    test('Android manifest registers the static shortcuts', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:name="android.app.shortcuts"'));
      expect(manifest, contains('android:resource="@xml/shortcuts"'));
      expect(manifest, contains('android:scheme="fox"'));
    });

    test('iOS Info.plist declares the same shortcut items', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('<key>UIApplicationShortcutItems</key>'));
      for (final id in shortcutIds) {
        expect(plist, contains('<string>$id</string>'));
      }
    });

    test('iOS host and Dart agree on the shortcut channel', () {
      final appDelegate =
          File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(appDelegate, contains(foxShortcutsChannelName));
      expect(appDelegate, contains('getPendingShortcuts'));
      expect(appDelegate, contains('performActionFor shortcutItem'));
    });
  });
}
