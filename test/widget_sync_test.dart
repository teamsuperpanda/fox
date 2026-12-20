import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/app.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/widget_snapshot.dart';
import 'package:fox/services/widget_sync.dart';

import 'test_helpers.dart';

class FakeWidgetHost implements WidgetHost {
  FakeWidgetHost({this.fail = false, this.completer});

  final bool fail;
  final Completer<void>? completer;
  final List<String> snapshots = [];

  @override
  Future<void> updateSnapshot(String snapshotJson) async {
    snapshots.add(snapshotJson);
    if (completer != null) await completer!.future;
    if (fail) throw StateError('host unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('en'));

  group('MethodChannelWidgetHost', () {
    const channel = MethodChannel('fox/home_widgets');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('sends the snapshot JSON over the private channel', () async {
      MethodCall? received;
      messenger.setMockMethodCallHandler(channel, (call) async {
        received = call;
        return null;
      });
      const host = MethodChannelWidgetHost();

      await host.updateSnapshot('{"version":1}');

      expect(received?.method, 'sync');
      expect(received?.arguments, '{"version":1}');
    });

    test('ignores a platform that has no widget host', () async {
      const host = MethodChannelWidgetHost();

      await expectLater(
        host.updateSnapshot('{"version":1}'),
        completes,
      );
    });

    test('logs and swallows a platform error', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'disk', message: 'write failed');
      });
      const host = MethodChannelWidgetHost();

      await expectLater(
        host.updateSnapshot('{"version":1}'),
        completes,
      );
    });
  });

  group('WidgetSyncService', () {
    late NotesController controller;

    setUp(() async {
      controller = NotesController(MockRepository());
      await controller.load();
    });

    WidgetSyncService createService(
      WidgetHost host, {
      String Function()? accentColor,
      bool Function()? redactTitles,
      Listenable? extraListenables,
      Duration debounce = const Duration(milliseconds: 5),
    }) {
      return WidgetSyncService(
        controller: controller,
        host: host,
        localizations: () => l10n,
        accentColor: accentColor ?? () => '#8B9A6B',
        redactTitles: redactTitles,
        extraListenables: extraListenables,
        debounce: debounce,
      );
    }

    test('writes the current library on start', () async {
      await controller.mutations.addOrUpdate(
        title: 'First',
        content: noteContent('hello'),
      );
      final host = FakeWidgetHost();
      final service = createService(host);

      await service.start();
      service.dispose();

      expect(host.snapshots, hasLength(1));
      final snapshot = WidgetSnapshot.decode(host.snapshots.single)!;
      expect(snapshot.notes.single.title, 'First');
      expect(snapshot.notes.single.preview, 'hello');
    });

    test('refreshes after a note changes, debounced', () async {
      final host = FakeWidgetHost();
      final service = createService(host);
      await service.start();

      await controller.mutations.addOrUpdate(
        title: 'New',
        content: noteContent('body'),
      );
      await controller.mutations.addOrUpdate(
        title: 'Newer',
        content: noteContent('body'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(host.snapshots, hasLength(2));
      final snapshot = WidgetSnapshot.decode(host.snapshots.last)!;
      expect(
        snapshot.notes.map((note) => note.title),
        containsAll(['New', 'Newer']),
      );
      service.dispose();
    });

    test('refreshes when the accent or locale listenable changes', () async {
      final accent = ValueNotifier('#111111');
      final host = FakeWidgetHost();
      final service = createService(
        host,
        accentColor: () => accent.value,
        extraListenables: accent,
      );
      await service.start();

      accent.value = '#222222';
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(host.snapshots, hasLength(2));
      expect(WidgetSnapshot.decode(host.snapshots.last)!.accent, '#222222');
      service.dispose();
      accent.dispose();
    });

    test('redacts titles when the lock asks for it', () async {
      await controller.mutations.addOrUpdate(
        title: 'Private',
        content: noteContent('secret'),
      );
      final host = FakeWidgetHost();
      final service = createService(host, redactTitles: () => true);

      await service.start();

      final snapshot = WidgetSnapshot.decode(host.snapshots.single)!;
      expect(snapshot.redacted, isTrue);
      expect(snapshot.notes.single.title, isEmpty);
      expect(snapshot.notes.single.preview, isEmpty);
      expect(host.snapshots.single, isNot(contains('Private')));
      service.dispose();
    });

    test('a host failure is logged and does not escape', () async {
      final host = FakeWidgetHost(fail: true);
      final service = createService(host);

      await expectLater(service.start(), completes);
      expect(host.snapshots, hasLength(1));
      service.dispose();
    });

    test('coalesces a change that arrives mid-sync', () async {
      final completer = Completer<void>();
      final host = FakeWidgetHost(completer: completer);
      final service = createService(host);

      final first = service.start();
      await Future<void>.delayed(Duration.zero);
      final second = service.syncNow();
      completer.complete();
      await first;
      await second;
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(host.snapshots.length, greaterThanOrEqualTo(2));
      service.dispose();
    });

    test('stops refreshing after dispose', () async {
      final host = FakeWidgetHost();
      final service = createService(host);
      await service.start();
      service.dispose();

      await controller.mutations.addOrUpdate(
        title: 'After dispose',
        content: noteContent('body'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(host.snapshots, hasLength(1));
    });
  });

  group('FoxApp wiring', () {
    Future<({NotesController controller, FakeWidgetHost host})> pumpFoxApp(
      WidgetTester tester, {
      bool redact = false,
    }) async {
      final settings = SettingsService();
      final controller =
          NotesController(MemoryRepo(), settingsRepository: settings);
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Launched',
        content: noteContent('body'),
      );
      final host = FakeWidgetHost();
      final themeProvider = ThemeProvider(settingsRepository: settings);
      final localeProvider = LocaleProvider(settingsRepository: settings);

      await tester.pumpWidget(
        FoxApp(
          notesController: controller,
          themeProvider: themeProvider,
          localeProvider: localeProvider,
          widgetHost: host,
          redactWidgetTitles: redact,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return (controller: controller, host: host);
    }

    testWidgets('syncs the widget snapshot when the app starts',
        (tester) async {
      final result = await pumpFoxApp(tester);

      expect(result.host.snapshots, isNotEmpty);
      final snapshot = WidgetSnapshot.decode(result.host.snapshots.first)!;
      expect(snapshot.notes.single.title, 'Launched');
    });

    testWidgets('passes redaction through to the snapshot', (tester) async {
      final result = await pumpFoxApp(tester, redact: true);

      final snapshot = WidgetSnapshot.decode(result.host.snapshots.first)!;
      expect(snapshot.redacted, isTrue);
      expect(snapshot.notes.single.title, isEmpty);
      expect(result.host.snapshots.first, isNot(contains('Launched')));
    });
  });
}
