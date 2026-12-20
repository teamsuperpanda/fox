import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/home_page.dart';
import 'package:fox/models/note.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/services/flutter_local_notifications_platform.dart';
import 'package:fox/services/local_reminder_scheduler.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/reminder_policy.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_fakes.dart';
import 'test_helpers.dart';

ReminderMessage _message(Note note) => ReminderMessage(
      title: 'Reminder',
      body: note.title.isEmpty ? 'Untitled' : note.title,
      channelName: 'Reminders',
    );

Note _reminderNote(String id, DateTime? at, {String title = 'Note'}) {
  return makeNote(id: id, title: title, remindAt: at);
}

void main() {
  group('ReminderPolicy', () {
    final now = DateTime(2026, 3, 1, 12);
    const policy = ReminderPolicy();

    test('windows 14 days, sorts soonest first and counts expired', () {
      final plan = policy.plan(
        notes: [
          _reminderNote('expired', now.subtract(const Duration(minutes: 1))),
          _reminderNote('outside', now.add(const Duration(days: 15))),
          _reminderNote('late', now.add(const Duration(days: 13))),
          _reminderNote('tie-b', now.add(const Duration(hours: 2))),
          _reminderNote('tie-a', now.add(const Duration(hours: 2))),
          _reminderNote('soon', now.add(const Duration(hours: 1))),
          makeNote(id: 'none'),
        ],
        now: now,
        message: _message,
      );

      expect(
        plan.scheduled.map((n) => n.noteId),
        ['soon', 'tie-a', 'tie-b', 'late'],
      );
      expect(plan.queued, 1);
      expect(plan.expired, 1);
      expect(plan.scheduled.first.payload, 'fox://note/soon');
      expect(plan.scheduled.first.title, 'Reminder');
      expect(plan.scheduled.first.channelName, 'Reminders');
    });

    test('caps pending notifications and queues the overflow', () {
      final notes = [
        for (var i = 0; i < 200; i++)
          _reminderNote(
            'note-${i.toString().padLeft(3, '0')}',
            now.add(Duration(minutes: i + 1)),
          ),
      ];

      final plan = policy.plan(
        notes: notes,
        now: now,
        message: _message,
        maxPending: 64,
      );

      expect(plan.scheduled, hasLength(64));
      expect(plan.queued, 136);
      expect(plan.scheduled.first.noteId, 'note-000');
      expect(plan.scheduled.last.noteId, 'note-063');
      expect(plan.scheduled.any((n) => n.noteId == 'note-064'), isFalse);
    });

    test('derives a stable 31-bit notification id per note', () {
      final first = reminderIdForNote('note-1');
      expect(first, reminderIdForNote('note-1'));
      expect(first, isNot(reminderIdForNote('note-2')));
      expect(first, inInclusiveRange(0, 0x7fffffff));
    });
  });

  group('LocalReminderScheduler', () {
    late FakeClock clock;
    late FakeReminderPlatform platform;
    late LocalReminderScheduler scheduler;

    setUp(() {
      clock = FakeClock(DateTime(2026, 3, 1, 12));
      platform = FakeReminderPlatform();
      scheduler = LocalReminderScheduler(
        platform: platform,
        message: _message,
        clock: clock.call,
      );
    });

    tearDown(() {
      scheduler.dispose();
    });

    test('never requests notification permission on initialize or sync',
        () async {
      await scheduler.initialize();
      await scheduler.sync([
        _reminderNote('a', clock.now.add(const Duration(hours: 1))),
      ]);

      expect(platform.requestNotificationsCount, 0);
      expect(platform.scheduled, hasLength(1));
    });

    test('arms the rolling window soonest first and counts queued', () async {
      final report = await scheduler.sync([
        _reminderNote(
            'expired', clock.now.subtract(const Duration(minutes: 1))),
        _reminderNote('later', clock.now.add(const Duration(hours: 2))),
        _reminderNote('outside', clock.now.add(const Duration(days: 15))),
        _reminderNote('soon', clock.now.add(const Duration(hours: 1))),
      ]);

      expect(platform.cancelAllCount, 1);
      expect(platform.scheduled.map((n) => n.noteId), ['soon', 'later']);
      expect(report.scheduled, 2);
      expect(report.queued, 1);
      expect(report.expired, 1);
      expect(report.timeZoneChanged, isFalse);
      expect(report.exactAlarmsFallback, isFalse);
    });

    test('falls back to inexact alarms when exact alarms are unavailable',
        () async {
      platform
        ..exactApply = true
        ..exactAllowed = false;

      final report = await scheduler.sync([
        _reminderNote('a', clock.now.add(const Duration(hours: 1))),
      ]);

      expect(report.exactAlarmsFallback, isTrue);
      expect(platform.exactFlags, [false]);
    });

    test('uses exact alarms when the permission is granted', () async {
      platform
        ..exactApply = true
        ..exactAllowed = true;

      final report = await scheduler.sync([
        _reminderNote('a', clock.now.add(const Duration(hours: 1))),
      ]);

      expect(report.exactAlarmsFallback, isFalse);
      expect(platform.exactFlags, [true]);
    });

    test('requests permission once when setting the first reminder', () async {
      platform
        ..notificationsEnabledValue = false
        ..requestNotificationsResult = true;

      final first = await scheduler.prepareReminder();
      expect(first.permissionRequested, isTrue);
      expect(first.status.notificationsEnabled, isTrue);
      expect(platform.requestNotificationsCount, 1);

      final second = await scheduler.prepareReminder();
      expect(second.permissionRequested, isFalse);
      expect(second.status.notificationsEnabled, isTrue);
      expect(platform.requestNotificationsCount, 1);
    });

    test('keeps reminders saved when permission is denied and re-arms later',
        () async {
      platform
        ..notificationsEnabledValue = false
        ..requestNotificationsResult = false;
      final notes = [
        _reminderNote('a', clock.now.add(const Duration(hours: 1))),
      ];

      final setup = await scheduler.prepareReminder();
      expect(setup.permissionRequested, isTrue);
      expect(setup.status.notificationsEnabled, isFalse);

      final denied = await scheduler.sync(notes);
      expect(denied.scheduled, 0);
      expect(denied.queued, 1);
      expect(platform.scheduled, isEmpty);

      platform.notificationsEnabledValue = true;
      final granted = await scheduler.sync(notes);
      expect(granted.scheduled, 1);
      expect(platform.scheduled.single.noteId, 'a');
    });

    test('200 reminders keep the 65th queued and top it up after earlier fire',
        () async {
      final notes = [
        for (var i = 0; i < 200; i++)
          _reminderNote(
            'note-${i.toString().padLeft(3, '0')}',
            clock.now.add(Duration(minutes: 30 * (i + 1))),
          ),
      ];

      final first = await scheduler.sync(notes);
      expect(first.scheduled, 64);
      expect(first.queued, 136);
      expect(platform.pending, hasLength(64));
      expect(platform.scheduled.any((n) => n.noteId == 'note-064'), isFalse);

      clock.advance(const Duration(minutes: 30 * 10 + 1));
      final toppedUp = await scheduler.sync(notes);
      expect(toppedUp.expired, 10);
      expect(toppedUp.scheduled, 64);
      expect(toppedUp.queued, 126);
      expect(platform.scheduled.first.noteId, 'note-010');
      expect(platform.scheduled.any((n) => n.noteId == 'note-064'), isTrue);
      expect(platform.pending, hasLength(64));
    });

    test('cancels the notification when a note is cleared or deleted',
        () async {
      final controller = NotesController(MemoryRepo(), reminders: scheduler);
      await controller.load();
      final at = clock.now.add(const Duration(hours: 1));
      await controller.mutations.addOrUpdate(
        title: 'Remind me',
        content: noteContent(),
        remindAt: at,
      );
      await pumpEventQueue();
      final note = controller.notes.single;
      expect(platform.scheduled.single.noteId, note.id);

      await controller.mutations.addOrUpdate(
        id: note.id,
        title: note.title,
        content: noteContent(),
        remindAt: null,
      );
      await pumpEventQueue();
      expect(platform.scheduled, isEmpty);
      expect(platform.pending, isEmpty);

      await controller.mutations.addOrUpdate(
        id: note.id,
        title: note.title,
        content: noteContent(),
        remindAt: at,
      );
      await pumpEventQueue();
      expect(platform.scheduled, hasLength(1));

      await controller.mutations.remove(note.id);
      await pumpEventQueue();
      expect(platform.scheduled, isEmpty);
      expect(platform.pending, isEmpty);

      await controller.mutations.restore(note.id);
      await pumpEventQueue();
      expect(platform.scheduled.single.noteId, note.id);
    });

    test('re-arms after a timezone change', () async {
      platform.timeZone = 'America/New_York';
      final notes = [
        _reminderNote('a', clock.now.add(const Duration(hours: 1))),
      ];
      final first = await scheduler.sync(notes);
      expect(first.timeZoneChanged, isFalse);

      platform.timeZone = 'Europe/Berlin';
      final second = await scheduler.sync(notes);

      expect(second.timeZoneChanged, isTrue);
      expect(second.scheduled, 1);
      expect(platform.cancelAllCount, 2);
      expect(platform.scheduled, hasLength(1));
    });

    test('a notification tap emits its deep link and tops up pending',
        () async {
      await scheduler.initialize();
      final links = <String>[];
      final subscription = scheduler.links.listen(links.add);
      final notes = [
        _reminderNote('a', clock.now.add(const Duration(hours: 1))),
      ];
      await scheduler.sync(notes);
      expect(platform.pending, hasLength(1));

      platform.tap('fox://note/a');
      await pumpEventQueue();

      expect(links, ['fox://note/a']);
      expect(platform.cancelAllCount, 2);
      await subscription.cancel();
    });

    test('a launch notification payload is replayed on the link stream',
        () async {
      platform.launchPayloadValue = 'fox://note/launched';
      final links = <String>[];
      final subscription = scheduler.links.listen(links.add);

      await scheduler.initialize();
      await pumpEventQueue();

      expect(links, ['fox://note/launched']);
      await subscription.cancel();
    });

    testWidgets('app resume and notification links reach the home page',
        (tester) async {
      final fake = FakeReminderScheduler();
      final controller = NotesController(
        MockRepository(),
        reminders: fake,
      );
      await controller.load();
      await controller.setFabAnimation(false);
      await controller.mutations.addOrUpdate(
        title: 'Reminder note',
        content: noteContent(),
      );
      final note = controller.notes.single;

      await tester.pumpWidget(
        buildTestApp(
          HomePage(
            controller: controller,
            notificationLinks: fake.links,
          ),
        ),
      );
      await tester.pump();
      expect(fake.syncCalls, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(fake.syncCalls, greaterThan(1));

      fake.emitLink('fox://note/${note.id}');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NoteDetailPage), findsOneWidget);
    });
  });

  group('zonedDateTimeFor', () {
    test('uses the daylight-saving offset of the target date', () {
      tzdata.initializeTimeZones();
      final newYork = tz.getLocation('America/New_York');

      final winter = zonedDateTimeFor(DateTime(2026, 1, 15, 9), newYork);
      final summer = zonedDateTimeFor(DateTime(2026, 7, 15, 9), newYork);

      expect(winter.toUtc(), DateTime.utc(2026, 1, 15, 14));
      expect(summer.toUtc(), DateTime.utc(2026, 7, 15, 13));
    });
  });
}
