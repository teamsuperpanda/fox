import 'package:fox/services/reminder_policy.dart';

/// OS notification operations the scheduler depends on.
///
/// Real builds use flutter_local_notifications; tests inject a fake platform
/// with a fake clock, so none of the scheduling logic needs a device.
abstract class ReminderPlatform {
  bool get isSupported;

  /// Maximum pending notifications the OS keeps. iOS caps this at 64; null
  /// means no cap beyond the scheduler's rolling window.
  int? get pendingCap;

  /// Whether exact alarms can require a user permission on this platform.
  bool get exactAlarmsApply;

  Future<void> initialize({
    required void Function(String payload) onNotificationTap,
  });

  /// A notification tap that launched the app from a cold start, if any.
  Future<String?> launchPayload();

  Future<void> cancelAllPending();

  Future<void> schedule(ReminderNotification notification,
      {required bool exact});

  Future<bool> notificationsEnabled();

  Future<bool> requestNotificationPermission();

  Future<bool> exactAlarmsAllowed();

  Future<bool> requestExactAlarmsPermission();

  Future<bool> openNotificationSettings();

  Future<String?> currentTimeZone();
}
