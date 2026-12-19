import 'package:fox/models/note.dart';

/// Localized text and channel name for one reminder notification.
class ReminderMessage {
  const ReminderMessage({
    required this.title,
    required this.body,
    required this.channelName,
  });

  final String title;
  final String body;
  final String channelName;
}

/// Builds the localized notification text for [note].
typedef ReminderMessageBuilder = ReminderMessage Function(Note note);

/// One reminder the OS should deliver.
class ReminderNotification {
  const ReminderNotification({
    required this.id,
    required this.noteId,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.channelName,
  });

  final int id;
  final String noteId;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final String channelName;

  /// Reuses the `fox://` handler so a tap opens the note.
  String get payload => 'fox://note/$noteId';
}

/// What a single sync should arm now and what waits for the next re-arm.
class ReminderPlan {
  const ReminderPlan({
    required this.scheduled,
    required this.queued,
    required this.expired,
  });

  /// Soonest first.
  final List<ReminderNotification> scheduled;

  /// Upcoming reminders left for a later sync: outside the window or over the
  /// pending-notification cap.
  final int queued;

  /// Reminders whose time has already passed.
  final int expired;
}

/// Pure reminder windowing and ordering, independent of the OS scheduler.
///
/// The schedule covers a rolling 14-day window, soonest first, and never arms
/// more than the platform's pending cap. Reminders beyond the window or cap
/// stay stored in the note and are armed by a later sync as earlier ones fire.
class ReminderPolicy {
  const ReminderPolicy({this.window = const Duration(days: 14)});

  final Duration window;

  ReminderPlan plan({
    required Iterable<Note> notes,
    required DateTime now,
    required ReminderMessageBuilder message,
    int? maxPending,
  }) {
    final collected = _collect(notes, now);
    final inWindow = _inWindow(collected.upcoming, now);
    final armed = inWindow.take(_cap(inWindow.length, maxPending));
    final queued = collected.upcoming.length - armed.length;
    final scheduled = <ReminderNotification>[
      for (final entry in armed)
        _notification(entry.note, entry.at, message(entry.note)),
    ];
    return ReminderPlan(
      scheduled: scheduled,
      queued: queued,
      expired: collected.expired,
    );
  }

  ({List<({Note note, DateTime at})> upcoming, int expired}) _collect(
    Iterable<Note> notes,
    DateTime now,
  ) {
    final upcoming = <({Note note, DateTime at})>[];
    var expired = 0;
    for (final note in notes) {
      final at = note.remindAt;
      if (at == null) continue;
      if (at.isAfter(now)) {
        upcoming.add((note: note, at: at));
      } else {
        expired++;
      }
    }
    upcoming.sort((a, b) {
      final byTime = a.at.compareTo(b.at);
      return byTime != 0 ? byTime : a.note.id.compareTo(b.note.id);
    });
    return (upcoming: upcoming, expired: expired);
  }

  int _inWindowCount(
          List<({Note note, DateTime at})> upcoming, DateTime deadline) =>
      upcoming.where((entry) => !entry.at.isAfter(deadline)).length;

  List<({Note note, DateTime at})> _inWindow(
    List<({Note note, DateTime at})> upcoming,
    DateTime now,
  ) {
    final deadline = now.add(window);
    final count = _inWindowCount(upcoming, deadline);
    return upcoming.take(count).toList(growable: false);
  }

  int _cap(int length, int? maxPending) {
    if (maxPending == null || maxPending > length) return length;
    return maxPending < 0 ? 0 : maxPending;
  }

  ReminderNotification _notification(
    Note note,
    DateTime at,
    ReminderMessage message,
  ) {
    return ReminderNotification(
      id: reminderIdForNote(note.id),
      noteId: note.id,
      scheduledAt: at,
      title: message.title,
      body: message.body,
      channelName: message.channelName,
    );
  }
}

/// Stable 31-bit notification id for a note id (FNV-1a), so re-arming uses the
/// same id without persisting a second identifier.
int reminderIdForNote(String noteId) {
  var hash = 0x811c9dc5;
  for (final unit in noteId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash & 0x7fffffff;
}
