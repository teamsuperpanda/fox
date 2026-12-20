import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/reminder_platform.dart';
import 'package:fox/services/reminder_policy.dart';
import 'package:fox/services/reminder_scheduler.dart';

/// Schedules per-note reminders through [ReminderPlatform].
///
/// Every [sync] cancels pending notifications and re-arms the current window
/// soonest first, so clears, deletes, timezone changes, DST and the iOS
/// 64-notification cap all resolve from the live note list.
class LocalReminderScheduler implements ReminderScheduler {
  LocalReminderScheduler({
    required ReminderPlatform platform,
    required ReminderMessageBuilder message,
    ReminderPolicy policy = const ReminderPolicy(),
    DateTime Function()? clock,
  })  : _platform = platform,
        _message = message,
        _policy = policy,
        _clock = clock ?? DateTime.now;

  final ReminderPlatform _platform;
  final ReminderMessageBuilder _message;
  final ReminderPolicy _policy;
  final DateTime Function() _clock;
  final StreamController<String> _links = StreamController<String>();

  bool _initialized = false;
  bool _unavailable = false;
  bool _permissionRequested = false;
  String? _timeZone;
  List<Note> _lastNotes = const [];
  Future<void> _syncTail = Future<void>.value();

  @override
  Stream<String> get links => _links.stream;

  bool get _supported => _platform.isSupported && !_unavailable;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!_platform.isSupported) return;
    try {
      await _platform.initialize(onNotificationTap: _onNotificationTap);
      final payload = await _platform.launchPayload();
      if (payload != null && payload.isNotEmpty) _links.add(payload);
    } catch (error) {
      _unavailable = true;
      debugPrint('ReminderScheduler: local notifications unavailable: $error');
      return;
    }
    try {
      _timeZone = await _platform.currentTimeZone();
    } catch (error) {
      debugPrint('ReminderScheduler: timezone lookup failed: $error');
    }
  }

  @override
  Future<ReminderStatus> status() async {
    await initialize();
    if (!_supported) return const ReminderStatus.unsupported();
    try {
      final enabled = await _platform.notificationsEnabled();
      final exactApply = _platform.exactAlarmsApply;
      final exactAllowed = !exactApply || await _platform.exactAlarmsAllowed();
      return ReminderStatus(
        supported: true,
        notificationsEnabled: enabled,
        exactAlarmsApply: exactApply,
        exactAlarmsAllowed: exactAllowed,
      );
    } catch (error) {
      debugPrint('ReminderScheduler: failed to read status: $error');
      return const ReminderStatus.unsupported();
    }
  }

  @override
  Future<ReminderSetupResult> prepareReminder() async {
    await initialize();
    if (!_supported) {
      return const ReminderSetupResult(
        status: ReminderStatus.unsupported(),
        permissionRequested: false,
      );
    }
    var current = await status();
    if (!current.supported ||
        current.notificationsEnabled ||
        _permissionRequested) {
      return ReminderSetupResult(status: current, permissionRequested: false);
    }
    _permissionRequested = true;
    try {
      final granted = await _platform.requestNotificationPermission();
      current = ReminderStatus(
        supported: current.supported,
        notificationsEnabled: granted,
        exactAlarmsApply: current.exactAlarmsApply,
        exactAlarmsAllowed: current.exactAlarmsAllowed,
      );
    } catch (error) {
      debugPrint('ReminderScheduler: permission request failed: $error');
    }
    return ReminderSetupResult(status: current, permissionRequested: true);
  }

  @override
  Future<ReminderSyncReport> sync(Iterable<Note> notes) {
    final notesList = List<Note>.unmodifiable(notes);
    final result = _syncTail.then((_) => _syncNow(notesList));
    _syncTail = _drain(result);
    return result;
  }

  Future<void> _drain(Future<ReminderSyncReport> result) async {
    try {
      await result;
    } catch (error) {
      debugPrint('ReminderScheduler: queued sync failed: $error');
    }
  }

  Future<ReminderSyncReport> _syncNow(List<Note> notes) async {
    await initialize();
    if (!_supported) return const ReminderSyncReport.unsupported();
    _lastNotes = notes;
    final timeZoneChanged = await _trackTimeZone();
    try {
      final current = await status();
      if (!current.supported) return const ReminderSyncReport.unsupported();
      final plan = _plan(notes);
      await _platform.cancelAllPending();
      final counts = await _arm(plan, current);
      return ReminderSyncReport(
        supported: true,
        scheduled: counts.scheduled,
        queued: counts.queued,
        expired: plan.expired,
        notificationsEnabled: current.notificationsEnabled,
        exactAlarmsApply: current.exactAlarmsApply,
        exactAlarmsAllowed: current.exactAlarmsAllowed,
        timeZoneChanged: timeZoneChanged,
      );
    } catch (error) {
      debugPrint('ReminderScheduler: sync failed: $error');
      return const ReminderSyncReport.unsupported();
    }
  }

  ReminderPlan _plan(List<Note> notes) => _policy.plan(
        notes: notes,
        now: _clock(),
        message: _message,
        maxPending: _platform.pendingCap,
      );

  Future<({int scheduled, int queued})> _arm(
    ReminderPlan plan,
    ReminderStatus current,
  ) async {
    if (!current.notificationsEnabled) {
      return (scheduled: 0, queued: plan.queued + plan.scheduled.length);
    }
    final exactAllowed =
        !current.exactAlarmsApply || current.exactAlarmsAllowed;
    var scheduled = 0;
    var queued = plan.queued;
    for (final notification in plan.scheduled) {
      try {
        await _platform.schedule(notification, exact: exactAllowed);
        scheduled++;
      } catch (error) {
        queued++;
        debugPrint(
          'ReminderScheduler: failed to schedule '
          '${notification.noteId}: $error',
        );
      }
    }
    return (scheduled: scheduled, queued: queued);
  }

  Future<bool> _trackTimeZone() async {
    try {
      final current = await _platform.currentTimeZone();
      if (current == null) return false;
      final changed = _timeZone != null && _timeZone != current;
      _timeZone = current;
      return changed;
    } catch (error) {
      debugPrint('ReminderScheduler: timezone lookup failed: $error');
      return false;
    }
  }

  void _onNotificationTap(String payload) {
    if (payload.isNotEmpty) _links.add(payload);
    if (_lastNotes.isNotEmpty) unawaited(sync(_lastNotes));
  }

  @override
  Future<void> openNotificationSettings() async {
    if (!_supported) return;
    try {
      await _platform.openNotificationSettings();
    } catch (error) {
      debugPrint('ReminderScheduler: could not open settings: $error');
    }
  }

  @override
  Future<void> openExactAlarmSettings() async {
    if (!_supported || !_platform.exactAlarmsApply) return;
    try {
      await _platform.requestExactAlarmsPermission();
    } catch (error) {
      debugPrint(
          'ReminderScheduler: could not open exact alarm settings: $error');
    }
  }

  void dispose() {
    unawaited(_links.close());
  }
}
