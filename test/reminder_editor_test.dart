import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/reminder_scheduler.dart';
import 'package:fox/widgets/note_list.dart';

import 'reminder_fakes.dart';
import 'test_helpers.dart';

void main() {
  late MockRepository repo;
  late FakeReminderScheduler scheduler;
  late NotesController controller;

  setUp(() {
    repo = MockRepository();
    scheduler = FakeReminderScheduler();
    controller = NotesController(repo, reminders: scheduler);
  });

  tearDown(() {
    scheduler.dispose();
  });

  testWidgets('bell opens date and time pickers and sets a reminder',
      (tester) async {
    await controller.load();
    await tester.pumpWidget(
      buildTestApp(NoteDetailPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Reminder draft');
    await tester.pump();

    expect(find.byTooltip('Set reminder'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    expect(scheduler.prepareCalls, 0);
    final bell = find.byTooltip('Set reminder');
    expect(tester.getSize(bell).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(bell).height, greaterThanOrEqualTo(48));

    await tester.tap(bell);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Reminder'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Date'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Time'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'Date'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ListTile, 'Time'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Set reminder'));
    await tester.pumpAndSettle();
    expect(scheduler.prepareCalls, 1);
    expect(find.text('Reminder set'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(repo.notes.single.remindAt, isNotNull);
    expect(
      repo.notes.single.remindAt!.isAfter(DateTime.now()),
      isTrue,
    );
    expect(scheduler.synced.last.single.remindAt, isNotNull);
  });

  testWidgets('editing bell shows clear reminder and cancels the reminder',
      (tester) async {
    await controller.load();
    final initial = DateTime.now().add(const Duration(hours: 2));
    await controller.mutations.addOrUpdate(
      title: 'Existing',
      content: noteContent(),
      remindAt: initial,
    );
    final existing = controller.notes.single;

    await tester.pumpWidget(
      buildTestApp(
        NoteDetailPage(existing: existing, controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit reminder'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    await tester.tap(find.byTooltip('Edit reminder'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextButton, 'Clear reminder'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Clear reminder'));
    await tester.pumpAndSettle();
    expect(find.text('Reminder cleared'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(repo.notes.single.remindAt, isNull);
    expect(scheduler.synced.last.single.remindAt, isNull);
  });

  testWidgets('rejects a reminder in the past and keeps the dialog open',
      (tester) async {
    await controller.load();
    final past = DateTime.now().subtract(const Duration(days: 1));
    await controller.mutations.addOrUpdate(
      title: 'Past',
      content: noteContent(),
      remindAt: past,
    );
    final existing = controller.notes.single;

    await tester.pumpWidget(
      buildTestApp(
        NoteDetailPage(existing: existing, controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit reminder'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Set reminder'));
    await tester.pump();
    expect(find.text('Choose a time in the future.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('permission denial is explained and linked to settings',
      (tester) async {
    scheduler.setupResult = const ReminderSetupResult(
      status: ReminderStatus(
        supported: true,
        notificationsEnabled: false,
        exactAlarmsApply: false,
        exactAlarmsAllowed: true,
      ),
      permissionRequested: true,
    );
    await controller.load();
    await tester.pumpWidget(
      buildTestApp(NoteDetailPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Denied draft');
    await tester.pump();

    await tester.tap(find.byTooltip('Set reminder'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Set reminder'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Reminders are saved but will not appear until you allow '
        'notifications in system settings.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    expect(scheduler.openNotificationSettingsCalls, 1);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(repo.notes.single.remindAt, isNotNull);
  });

  testWidgets('exact alarm fallback is explained and linked to settings',
      (tester) async {
    scheduler.setupResult = const ReminderSetupResult(
      status: ReminderStatus(
        supported: true,
        notificationsEnabled: true,
        exactAlarmsApply: true,
        exactAlarmsAllowed: false,
      ),
      permissionRequested: false,
    );
    await controller.load();
    await tester.pumpWidget(
      buildTestApp(NoteDetailPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Denied draft');
    await tester.pump();

    await tester.tap(find.byTooltip('Set reminder'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Set reminder'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Reminders may arrive a few minutes late until you allow exact '
        'alarms in system settings.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    expect(scheduler.openExactAlarmSettingsCalls, 1);
  });

  testWidgets('reminder dialog fits 320 px at 200 percent text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await controller.load();
    await tester.pumpWidget(
      buildTestApp(
        NoteDetailPage(controller: controller),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Set reminder'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
    final dateTile = tester.getSize(find.widgetWithText(ListTile, 'Date'));
    expect(dateTile.height, greaterThanOrEqualTo(48));
    final timeTile = tester.getSize(find.widgetWithText(ListTile, 'Time'));
    expect(timeTile.height, greaterThanOrEqualTo(48));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(AlertDialog)),
    );
    expect(find.text(l10n.reminderDate), findsOneWidget);
    expect(find.text(l10n.reminderTime), findsOneWidget);
  });

  testWidgets('note list shows a labelled reminder badge', (tester) async {
    final now = DateTime.now();
    final note = makeNote(
      title: 'Remember',
      remindAt: now.add(const Duration(hours: 2)),
    );
    await controller.load();
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      buildTestApp(
        Scaffold(body: NoteList(controller: controller, notes: [note])),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Reminder: ')), findsOneWidget);
    handle.dispose();

    final withoutReminder = makeNote(id: 'plain', title: 'Plain');
    await tester.pumpWidget(
      buildTestApp(
        Scaffold(
          body: NoteList(controller: controller, notes: [withoutReminder]),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
  });
}
