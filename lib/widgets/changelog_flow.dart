import 'package:flutter/material.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/changelog.dart';
import 'package:fox/widgets/changelog_dialog.dart';

/// Opens the changelog from the home menu. It never appears automatically.
class ChangelogFlow {
  Future<void> show(BuildContext context) async {
    String? version;
    try {
      version = (await AppInfo.load()).version;
    } catch (_) {
      version = null;
    }
    if (!context.mounted) return;
    final entries = version == null ? changelogEntries : entriesUpTo(version);
    await showChangelog(
      context,
      entries.isEmpty ? changelogEntries : entries,
    );
  }
}
