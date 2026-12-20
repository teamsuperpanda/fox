import 'dart:async';

import 'package:fox/models/note.dart';

/// Current notification and exact-alarm state the UI can explain.
class ReminderStatus {
  const ReminderStatus({
    required this.supported,
    required this.notificationsEnabled,
    required this.exactAlarmsApply,
    required this.exactAlarmsAllowed,
  });

  const ReminderStatus.unsupported()
      : supported = false,
        notificationsEnabled = false,
        exactAlarmsApply = false,
        exactAlarmsAllowed = true;

  final bool supported;
  final bool notificationsEnabled;
  final bool exactAlarmsApply;
  final bool exactAlarmsAllowed;

  bool get exactAlarmsUnavailable =>
      supported && exactAlarmsApply && !exactAlarmsAllowed;
}

/// Outcome of preparing notification permission for a newly set reminder.
class ReminderSetupResult {
  const ReminderSetupResult({
    required this.status,
    required this.permissionRequested,
  });

  final ReminderStatus status;
  final bool permissionRequested;
}

/// What one sync did, for tests and diagnostics.
class ReminderSyncReport {
  const ReminderSyncReport({
    required this.supported,
    required this.scheduled,
    required this.queued,
    required this.expired,
    required this.notificationsEnabled,
    required this.exactAlarmsApply,
    required this.exactAlarmsAllowed,
    required this.timeZoneChanged,
  });

  const ReminderSyncReport.unsupported()
      : supported = false,
        scheduled = 0,
        queued = 0,
        expired = 0,
        notificationsEnabled = false,
        exactAlarmsApply = false,
        exactAlarmsAllowed = true,
        timeZoneChanged = false;

  final bool supported;
  final int scheduled;
  final int queued;
  final int expired;
  final bool notificationsEnabled;
  final bool exactAlarmsApply;
  final bool exactAlarmsAllowed;
  final bool timeZoneChanged;

  bool get exactAlarmsFallback =>
      supported && exactAlarmsApply && !exactAlarmsAllowed;
}

/// The app's reminder scheduling seam.
abstract class ReminderScheduler {
  /// `fox://` links emitted when the user taps a reminder notification.
  Stream<String> get links;

  Future<void> initialize();

  /// Re-arms the rolling window from the live notes.
  Future<ReminderSyncReport> sync(Iterable<Note> notes);

  /// Requests permission the first time a reminder is set; never on startup.
  Future<ReminderSetupResult> prepareReminder();

  Future<ReminderStatus> status();

  Future<void> openNotificationSettings();

  Future<void> openExactAlarmSettings();
}

/// Default when no scheduler is wired, e.g. tests that do not exercise
/// reminders. Reminders are still stored on the note, just never armed.
class DisabledReminderScheduler implements ReminderScheduler {
  const DisabledReminderScheduler();

  @override
  Stream<String> get links => const Stream.empty();

  @override
  Future<void> initialize() => Future<void>.value();

  @override
  Future<ReminderSyncReport> sync(Iterable<Note> notes) async =>
      const ReminderSyncReport.unsupported();

  @override
  Future<ReminderSetupResult> prepareReminder() async =>
      const ReminderSetupResult(
        status: ReminderStatus.unsupported(),
        permissionRequested: false,
      );

  @override
  Future<ReminderStatus> status() async => const ReminderStatus.unsupported();

  @override
  Future<void> openNotificationSettings() => Future<void>.value();

  @override
  Future<void> openExactAlarmSettings() => Future<void>.value();
}
