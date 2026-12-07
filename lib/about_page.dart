import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/widgets/app_version_text.dart';

/// Local About screen: version, licence, source code and the bundled licence
/// registry. Nothing here makes a network request; the licence list comes
/// from Flutter's in-app registry.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.about)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        children: [
          const _AboutHeading(),
          const SizedBox(height: 24),
          Text(
            l10n.openSourceLine,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          const _ProjectInfoCard(),
          const SizedBox(height: 16),
          const _LicencesTile(),
        ],
      ),
    );
  }
}

class _AboutHeading extends StatelessWidget {
  const _AboutHeading();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      children: [
        Image.asset(
          'assets/images/icon/icon.png',
          width: 88,
          height: 88,
          cacheWidth: 176,
        ),
        const SizedBox(height: 12),
        Text(AppInfo.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        AppVersionText(style: muted),
        const SizedBox(height: 4),
        Text(
          l10n.aboutTagline,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ProjectInfoCard extends StatelessWidget {
  const _ProjectInfoCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return _InfoCard(
      children: [
        _InfoTile(
          icon: Icons.code,
          label: l10n.repository,
          value: AppInfo.repositoryUrl,
          trailing: IconButton(
            tooltip: l10n.copyLink,
            icon: const Icon(Icons.copy, size: 20),
            onPressed: () => unawaited(_copyRepositoryLink(context)),
          ),
        ),
        const Divider(height: 1),
        _InfoTile(
          icon: Icons.gavel,
          label: l10n.licence,
          value: AppInfo.licenseName,
        ),
        const Divider(height: 1),
        _InfoTile(
          icon: Icons.lock_outline,
          label: l10n.privacy,
          value: l10n.privacyStatement,
        ),
        const Divider(height: 1),
        _InfoTile(
          icon: Icons.favorite_outline,
          label: l10n.madeBy(AppInfo.teamName),
        ),
      ],
    );
  }

  Future<void> _copyRepositoryLink(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    var message = l10n.linkCopied;
    // Clipboard access can be unavailable; the link is still on screen to
    // copy by hand, so the message must say which outcome happened.
    try {
      await Clipboard.setData(const ClipboardData(text: AppInfo.repositoryUrl));
    } catch (error) {
      debugPrint('AboutPage: clipboard unavailable: $error');
      message = l10n.linkCopyFailed;
    }
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }
}

class _LicencesTile extends StatelessWidget {
  const _LicencesTile();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return ListTile(
      leading: const Icon(Icons.description_outlined),
      title: Text(l10n.openSourceLicences),
      trailing: const Icon(Icons.chevron_right),
      contentPadding: EdgeInsets.zero,
      onTap: () async {
        final info = await AppInfo.version();
        if (!context.mounted) return;
        showLicensePage(
          context: context,
          applicationName: AppInfo.name,
          applicationVersion: '${info.version} (${info.buildNumber})',
          applicationLegalese: '${AppInfo.licenseName}, ${AppInfo.teamName}',
        );
      },
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: children),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: colorScheme.primary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                if (value case final value?) ...[
                  const SizedBox(height: 2),
                  SelectableText(value, style: const TextStyle(height: 1.3)),
                ],
              ],
            ),
          ),
          if (trailing case final trailing?) trailing,
        ],
      ),
    );
  }
}
