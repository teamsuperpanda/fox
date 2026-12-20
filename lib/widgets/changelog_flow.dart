import 'package:flutter/material.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/changelog.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/changelog_dialog.dart';

/// Coordinates the menu entry and the once-per-update changelog dialog.
class ChangelogFlow {
  bool _checked = false;

  Future<String?> _currentVersion() async {
    try {
      return (await AppInfo.load()).version;
    } catch (_) {
      return null;
    }
  }

  /// Shows the changelog after an update and records the version seen. A
  /// fresh install only records the current version; the menu entry remains
  /// available to read it later.
  Future<void> maybeShow(
      BuildContext context, NotesController controller) async {
    if (_checked || controller.loading) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final version = await _currentVersion();
    if (version == null) return;
    final lastSeen = controller.lastSeenVersion;
    if (lastSeen == version) {
      _checked = true;
      return;
    }
    final entries = entriesSince(lastSeen, version);
    _checked = true;
    if (entries.isEmpty) return;
    if (lastSeen == null &&
        !controller.onboardingComplete &&
        !controller.hasNotes) {
      await _markSeen(controller, version);
      return;
    }
    if (!context.mounted) return;
    await showChangelogDialog(context, entries);
    await _markSeen(controller, version);
  }

  /// Always opens the latest changelog from the menu.
  Future<void> show(BuildContext context, NotesController controller) async {
    final version = await _currentVersion();
    if (!context.mounted) return;
    final entry =
        version == null ? changelogEntries.first : latestEntryFor(version);
    await showChangelogDialog(context, [entry]);
    if (version != null) await _markSeen(controller, version);
  }

  Future<void> _markSeen(NotesController controller, String version) async {
    try {
      await controller.setLastSeenVersion(version);
    } catch (e) {
      debugPrint('ChangelogFlow: failed to record seen version: $e');
    }
  }
}
