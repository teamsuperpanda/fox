import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/reminder_scheduler.dart';
import 'package:fox/widgets/settings/reminders_settings_section.dart';

import 'reminder_fakes.dart';
import 'test_helpers.dart';

void main() {
  late FakeReminderScheduler scheduler;

  setUp(() {
    scheduler = FakeReminderScheduler();
  });

  tearDown(() {
    scheduler.dispose();
  });

  Widget wrap(Widget child) => buildTestApp(Scaffold(body: child));

  testWidgets('loading state shows a progress indicator', (tester) async {
    await tester.pumpWidget(
      wrap(RemindersSettingsSection(scheduler: scheduler)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Notifications are on'), findsOneWidget);
  });

  testWidgets('denied notifications are explained and settings can be opened',
      (tester) async {
    scheduler.statusValue = const ReminderStatus(
      supported: true,
      notificationsEnabled: false,
      exactAlarmsApply: false,
      exactAlarmsAllowed: true,
    );

    await tester.pumpWidget(
      wrap(RemindersSettingsSection(scheduler: scheduler)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notifications are off'), findsOneWidget);
    expect(
      find.text(
        'Reminders are saved but will not appear until you allow '
        'notifications in system settings.',
      ),
      findsOneWidget,
    );
    final tile = find.widgetWithText(ListTile, 'Notification settings');
    expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(scheduler.openNotificationSettingsCalls, 1);
  });

  testWidgets('exact alarm fallback is explained with an action',
      (tester) async {
    scheduler.statusValue = const ReminderStatus(
      supported: true,
      notificationsEnabled: true,
      exactAlarmsApply: true,
      exactAlarmsAllowed: false,
    );

    await tester.pumpWidget(
      wrap(RemindersSettingsSection(scheduler: scheduler)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Exact alarms are off'), findsOneWidget);
    expect(
      find.text(
        'Reminders may arrive a few minutes late until you allow exact '
        'alarms in system settings.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Allow exact alarms'));
    await tester.pumpAndSettle();
    expect(scheduler.openExactAlarmSettingsCalls, 1);
  });

  testWidgets('unsupported devices say so instead of showing controls',
      (tester) async {
    scheduler.statusValue = const ReminderStatus.unsupported();

    await tester.pumpWidget(
      wrap(RemindersSettingsSection(scheduler: scheduler)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reminders are not available on this device.'),
        findsOneWidget);
    expect(find.text('Notification settings'), findsNothing);
  });

  testWidgets('a status failure offers a retry', (tester) async {
    final failing = _FlakyReminderScheduler();
    await tester.pumpWidget(
      wrap(RemindersSettingsSection(scheduler: failing)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not read reminder settings'), findsOneWidget);
    expect(find.byTooltip('Retry'), findsOneWidget);

    failing.fail = false;
    await tester.tap(find.byTooltip('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications are on'), findsOneWidget);
  });

  testWidgets('fits narrow width at 200 percent text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    scheduler.statusValue = const ReminderStatus(
      supported: true,
      notificationsEnabled: false,
      exactAlarmsApply: true,
      exactAlarmsAllowed: false,
    );

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: RemindersSettingsSection(scheduler: scheduler),
          ),
        ),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Notifications are off'), findsOneWidget);
  });
}

class _FlakyReminderScheduler extends FakeReminderScheduler {
  bool fail = true;

  @override
  Future<ReminderStatus> status() {
    if (fail) return Future.error(StateError('status failed'));
    return super.status();
  }
}
