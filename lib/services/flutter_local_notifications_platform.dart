import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:fox/services/reminder_platform.dart';
import 'package:fox/services/reminder_policy.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The production [ReminderPlatform] backed by flutter_local_notifications,
/// flutter_timezone and the timezone database.
class FlutterLocalNotificationsPlatform implements ReminderPlatform {
  FlutterLocalNotificationsPlatform({
    FlutterLocalNotificationsPlugin? plugin,
    TargetPlatform? targetPlatform,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _targetOverride = targetPlatform;

  final FlutterLocalNotificationsPlugin _plugin;
  final TargetPlatform? _targetOverride;
  bool _timeZonesLoaded = false;

  TargetPlatform get _target => _targetOverride ?? defaultTargetPlatform;

  @override
  bool get isSupported =>
      _target == TargetPlatform.android || _target == TargetPlatform.iOS;

  @override
  int? get pendingCap => _target == TargetPlatform.iOS ? 64 : null;

  @override
  bool get exactAlarmsApply => _target == TargetPlatform.android;

  @override
  Future<void> initialize({
    required void Function(String payload) onNotificationTap,
  }) async {
    if (!isSupported) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) onNotificationTap(payload);
      },
    );
  }

  @override
  Future<String?> launchPayload() async {
    if (!isSupported) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    final payload = details.notificationResponse?.payload;
    return payload == null || payload.isEmpty ? null : payload;
  }

  @override
  Future<void> cancelAllPending() async {
    if (!isSupported) return;
    await _plugin.cancelAllPendingNotifications();
  }

  @override
  Future<void> schedule(
    ReminderNotification notification, {
    required bool exact,
  }) async {
    final location = await _location();
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    await _plugin.zonedSchedule(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      scheduledDate: zonedDateTimeFor(notification.scheduledAt, location),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'fox_reminders',
          notification.channelName,
          channelDescription: notification.channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: mode,
      payload: notification.payload,
    );
  }

  @override
  Future<bool> notificationsEnabled() async {
    if (_target == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? false;
    }
    if (_target == TargetPlatform.iOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final options = await ios?.checkPermissions();
      return options?.isEnabled ?? false;
    }
    return false;
  }

  @override
  Future<bool> requestNotificationPermission() async {
    if (_target == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (_target == TargetPlatform.iOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(
            alert: true,
            sound: true,
            badge: true,
          ) ??
          false;
    }
    return false;
  }

  @override
  Future<bool> exactAlarmsAllowed() async {
    if (_target != TargetPlatform.android) return true;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> requestExactAlarmsPermission() async {
    if (_target != TargetPlatform.android) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestExactAlarmsPermission() ?? false;
  }

  @override
  Future<bool> openNotificationSettings() async {
    if (!isSupported) return false;
    return await _plugin.openAppNotificationSettings() ?? false;
  }

  @override
  Future<String?> currentTimeZone() async {
    if (!isSupported) return null;
    final timeZone = await FlutterTimezone.getLocalTimezone();
    _loadTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(timeZone.identifier));
    } catch (error) {
      debugPrint(
        'FlutterLocalNotificationsPlatform: unknown timezone '
        '"${timeZone.identifier}": $error',
      );
    }
    return timeZone.identifier;
  }

  Future<tz.Location> _location() async {
    if (!_timeZonesLoaded) await currentTimeZone();
    return tz.local;
  }

  void _loadTimeZones() {
    if (_timeZonesLoaded) return;
    tzdata.initializeTimeZones();
    _timeZonesLoaded = true;
  }
}

/// Converts a local wall-clock time into [location], applying that date's
/// daylight-saving offset rather than the offset at scheduling time.
tz.TZDateTime zonedDateTimeFor(DateTime local, tz.Location location) {
  return tz.TZDateTime(
    location,
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
    local.second,
    local.millisecond,
    local.microsecond,
  );
}
