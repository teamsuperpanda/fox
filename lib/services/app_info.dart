import 'package:package_info_plus/package_info_plus.dart';

/// App identity and version information shown on the About screen.
///
/// Flutter fills [PackageInfo] from the `version:` field in `pubspec.yaml`
/// when it builds the app, so the version and build cannot drift from
/// pubspec and no constant has to be kept in step by hand.
class AppInfo {
  const AppInfo._();

  static const name = 'Fox';
  static const repositoryUrl = 'https://github.com/teamsuperpanda/fox';
  static const playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.teamsuperpanda.fox';
  static const appStoreUrl = 'https://apps.apple.com/app/fox-list/id1625597940';
  static const licenseName = 'PolyForm Noncommercial 1.0.0';
  static const teamName = 'Team Super Panda';

  /// The version and build number of the running build.
  static Future<PackageInfo> load() => PackageInfo.fromPlatform();
}
