import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/widgets/app_version_text.dart';
import 'package:url_launcher/url_launcher.dart';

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
        const _LinksCard(),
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
}

class _LinksCard extends StatelessWidget {
  const _LinksCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final copyButton = IconButton(
      tooltip: l10n.copyLink,
      icon: const Icon(Icons.copy, size: 20),
      onPressed: () => unawaited(_copyRepositoryLink(context)),
    );

    return Column(
      children: [
        _InfoTile(
          icon: Icons.code,
          label: l10n.repository,
          value: AppInfo.repositoryUrl,
          onTap: () => unawaited(_openLink(context, AppInfo.repositoryUrl)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              copyButton,
              const Icon(Icons.open_in_new, size: 20),
            ],
          ),
        ),
        const Divider(height: 1),
        _storeTile(context, Icons.shop_outlined, l10n.googlePlay,
            AppInfo.playStoreUrl),
        const Divider(height: 1),
        _storeTile(context, Icons.apple, l10n.appStore, AppInfo.appStoreUrl),
      ],
    );
  }

  Widget _storeTile(
    BuildContext context,
    IconData icon,
    String label,
    String url,
  ) {
    return _InfoTile(
      icon: icon,
      label: label,
      value: url,
      onTap: () => unawaited(_openLink(context, url)),
      trailing: const Icon(Icons.open_in_new, size: 20),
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
    if (!context.mounted) return;
    const FeedbackService().message(context, message, messenger: messenger);
  }

  /// Hands the link to the system browser; the app itself never makes a
  /// request, so a failure is reported rather than silently swallowed.
  Future<void> _openLink(BuildContext context, String url) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('AboutPage: could not open $url: $error');
    }
    if (!opened && context.mounted) {
      const FeedbackService()
          .message(context, l10n.linkOpenFailed, messenger: messenger);
    }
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
        final l10n = AppLocalizations.of(context);
        final version = await _licenceVersion(context);
        if (!context.mounted) return;
        showLicensePage(
          context: context,
          applicationName: AppInfo.name,
          applicationVersion: version ?? l10n.versionUnknown,
          applicationLegalese: '${AppInfo.licenseName}, ${AppInfo.teamName}',
        );
      },
    );
  }

  /// Null when the platform read fails, so the page still opens with the
  /// fallback version instead of staying unreachable.
  Future<String?> _licenceVersion(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    try {
      final info = await AppInfo.load();
      if (info.version.isEmpty || info.buildNumber.isEmpty) return null;
      return l10n.versionBuild(info.version, info.buildNumber);
    } catch (error) {
      debugPrint('AboutPage: could not read the version: $error');
      return null;
    }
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
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: colorScheme.primary),
            const SizedBox(width: 16),
            Expanded(child: _labels(context)),
            if (trailing case final trailing?) trailing,
          ],
        ),
      ),
    );
  }

  Widget _labels(BuildContext context) {
    final value = this.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (value != null) ...[
          const SizedBox(height: 2),
          // A selectable value owns the tap, so a link row would never open.
          // Only copyable, non-link rows stay selectable.
          if (onTap == null)
            SelectableText(value, style: const TextStyle(height: 1.3))
          else
            Text(value, style: const TextStyle(height: 1.3)),
        ],
      ],
    );
  }
}
