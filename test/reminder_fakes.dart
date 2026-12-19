import 'dart:async';

import 'package:fox/models/note.dart';
import 'package:fox/services/reminder_platform.dart';
import 'package:fox/services/reminder_policy.dart';
import 'package:fox/services/reminder_scheduler.dart';

class FakeClock {
  FakeClock(this.now);

  DateTime now;

  DateTime call() => now;

  void advance(Duration duration) {
    now = now.add(duration);
  }
}

class FakeReminderPlatform implements ReminderPlatform {
  FakeReminderPlatform({
    this.cap = 64,
    this.exactApply = false,
    this.exactAllowed = true,
    this.notificationsEnabledValue = true,
    this.timeZone = 'UTC',
  });

  int? cap;
  bool exactApply;
  bool exactAllowed;
  bool notificationsEnabledValue;
  String? timeZone;

  bool requestNotificationsResult = true;
  String? launchPayloadValue;
  void Function(String payload)? onNotificationTap;

  int initializeCount = 0;
  int cancelAllCount = 0;
  int requestNotificationsCount = 0;
  int requestExactAlarmsCount = 0;
  int openSettingsCount = 0;

  final List<ReminderNotification> scheduled = [];
  final List<bool> exactFlags = [];
  final List<int> pending = [];

  @override
  bool get isSupported => true;

  @override
  int? get pendingCap => cap;

  @override
  bool get exactAlarmsApply => exactApply;

  @override
  Future<void> initialize({
    required void Function(String payload) onNotificationTap,
  }) async {
    initializeCount++;
    this.onNotificationTap = onNotificationTap;
  }

  @override
  Future<String?> launchPayload() async => launchPayloadValue;

  @override
  Future<void> cancelAllPending() async {
    cancelAllCount++;
    scheduled.clear();
    exactFlags.clear();
    pending.clear();
  }

  @override
  Future<void> schedule(
    ReminderNotification notification, {
    required bool exact,
  }) async {
    scheduled.add(notification);
    exactFlags.add(exact);
    pending.add(notification.id);
  }

  @override
  Future<bool> notificationsEnabled() async => notificationsEnabledValue;

  @override
  Future<bool> requestNotificationPermission() async {
    requestNotificationsCount++;
    notificationsEnabledValue = requestNotificationsResult;
    return notificationsEnabledValue;
  }

  @override
  Future<bool> exactAlarmsAllowed() async => exactAllowed;

  @override
  Future<bool> requestExactAlarmsPermission() async {
    requestExactAlarmsCount++;
    return exactAllowed;
  }

  @override
  Future<bool> openNotificationSettings() async {
    openSettingsCount++;
    return true;
  }

  @override
  Future<String?> currentTimeZone() async => timeZone;

  void tap(String payload) => onNotificationTap?.call(payload);
}

class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({
    this.statusValue = const ReminderStatus(
      supported: true,
      notificationsEnabled: true,
      exactAlarmsApply: false,
      exactAlarmsAllowed: true,
    ),
  });

  ReminderStatus statusValue;
  ReminderSetupResult? setupResult;
  final StreamController<String> _links = StreamController<String>(sync: true);
  final List<List<Note>> synced = [];
  int initializeCalls = 0;
  int syncCalls = 0;
  int prepareCalls = 0;
  int openNotificationSettingsCalls = 0;
  int openExactAlarmSettingsCalls = 0;

  @override
  Stream<String> get links => _links.stream;

  void emitLink(String link) => _links.add(link);

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<ReminderSyncReport> sync(Iterable<Note> notes) async {
    syncCalls++;
    final snapshot = List<Note>.of(notes);
    synced.add(snapshot);
    final current = await status();
    final count = snapshot.where((note) => note.remindAt != null).length;
    return ReminderSyncReport(
      supported: current.supported,
      scheduled: current.notificationsEnabled ? count : 0,
      queued: current.notificationsEnabled ? 0 : count,
      expired: 0,
      notificationsEnabled: current.notificationsEnabled,
      exactAlarmsApply: current.exactAlarmsApply,
      exactAlarmsAllowed: current.exactAlarmsAllowed,
      timeZoneChanged: false,
    );
  }

  @override
  Future<ReminderSetupResult> prepareReminder() async {
    prepareCalls++;
    final result = setupResult;
    if (result != null) return result;
    return ReminderSetupResult(
      status: await status(),
      permissionRequested: false,
    );
  }

  @override
  Future<ReminderStatus> status() async => statusValue;

  @override
  Future<void> openNotificationSettings() async {
    openNotificationSettingsCalls++;
  }

  @override
  Future<void> openExactAlarmSettings() async {
    openExactAlarmSettingsCalls++;
  }

  void dispose() {
    unawaited(_links.close());
  }
}
