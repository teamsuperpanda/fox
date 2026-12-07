import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/app_info.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// "Version x (y)" for the running build, read from the platform at runtime.
///
/// Renders nothing until [PackageInfo] answers, so a rebuild never blanks the
/// line while the value is fetched.
class AppVersionText extends StatefulWidget {
  const AppVersionText({this.style, super.key});

  final TextStyle? style;

  @override
  State<AppVersionText> createState() => _AppVersionTextState();
}

class _AppVersionTextState extends State<AppVersionText> {
  late final Future<PackageInfo> _version = AppInfo.version();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<PackageInfo>(
      future: _version,
      builder: (context, snapshot) {
        final info = snapshot.data;
        if (info == null) return const SizedBox.shrink();
        return Text(
          l10n.versionBuild(info.version, info.buildNumber),
          style: widget.style,
        );
      },
    );
  }
}
