import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/changelog_entry.dart';
import 'package:fox/services/changelog.dart';
import 'package:fox/services/constants.dart';

/// Opens the changelog as a dialog on tablets and a full screen page on
/// phones. The newest entry starts expanded and older versions are collapsed.
Future<void> showChangelog(BuildContext context, List<ChangelogEntry> entries) {
  final isTablet =
      MediaQuery.sizeOf(context).shortestSide >= AppConstants.twoPaneBreakWidth;
  if (isTablet) {
    return showDialog<void>(
      context: context,
      builder: (_) => ChangelogDialog(entries: entries),
    );
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => ChangelogPage(entries: entries)),
  );
}

/// Tablet dialog wrapper around the changelog entries.
class ChangelogDialog extends StatelessWidget {
  const ChangelogDialog({required this.entries, super.key});

  final List<ChangelogEntry> entries;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.whatsNew),
      content: SizedBox(
        width: double.maxFinite,
        child: ChangelogEntriesView(entries: entries, shrinkWrap: true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}

/// Full screen changelog page used on phones.
class ChangelogPage extends StatelessWidget {
  const ChangelogPage({required this.entries, super.key});

  final List<ChangelogEntry> entries;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.whatsNew)),
      body: SafeArea(
        child: ChangelogEntriesView(entries: entries),
      ),
    );
  }
}

/// Scrollable version list. The first/current entry starts expanded; older
/// versions stay collapsed under their version heading.
class ChangelogEntriesView extends StatelessWidget {
  const ChangelogEntriesView({
    required this.entries,
    this.shrinkWrap = false,
    super.key,
  });

  final List<ChangelogEntry> entries;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: shrinkWrap,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: entries.length,
      itemBuilder: (context, index) => _EntryTile(
        entry: entries[index],
        initiallyExpanded: index == 0,
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.initiallyExpanded});

  final ChangelogEntry entry;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      initiallyExpanded: initiallyExpanded,
      title: Text(
        'v${entry.version}',
        style: theme.textTheme.titleMedium,
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in entry.groups) _GroupBlock(group: group),
      ],
    );
  }
}

class _GroupBlock extends StatelessWidget {
  const _GroupBlock({required this.group});

  final ChangelogGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            group.title,
            style: theme.textTheme.labelLarge
                ?.copyWith(color: theme.colorScheme.primary),
          ),
        ),
        for (final item in group.items) _BulletItem(text: item),
      ],
    );
  }
}

class _BulletItem extends StatelessWidget {
  const _BulletItem({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  '),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
