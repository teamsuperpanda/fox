import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/app_info.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// "Version x (y)" for the running build, read from the platform at runtime.
///
/// Renders nothing until [PackageInfo] answers, then a fallback string if the
/// platform read failed or reported no version, so the line is never blank.
class AppVersionText extends StatefulWidget {
  const AppVersionText({this.style, super.key});

  final TextStyle? style;

  @override
  State<AppVersionText> createState() => _AppVersionTextState();
}

class _AppVersionTextState extends State<AppVersionText> {
  late final Future<PackageInfo> _version = AppInfo.load();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<PackageInfo>(
      future: _version,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        final info = snapshot.data;
        final version = info?.version;
        final build = info?.buildNumber;
        if (info == null ||
            version == null ||
            version.isEmpty ||
            build == null ||
            build.isEmpty) {
          return Text(l10n.versionUnknown, style: widget.style);
        }
        return Text(
          l10n.versionBuild(version, build),
          style: widget.style,
        );
      },
    );
  }
}
