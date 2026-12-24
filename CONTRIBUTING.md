# Contributing

Contributions are welcome! Please follow these guidelines.

## Prerequisites

- Flutter SDK (stable channel, version pinned in `.fvmrc`)
- Dart (included with Flutter SDK)

## Setup

```bash
flutter pub get
```

> Hive adapters in `lib/models/` are handwritten. There is no `build_runner` step
> and no `*.g.dart` files to generate.

### iOS builds

iOS uses Swift Package Manager for Flutter's plugins, enabled through Flutter. There is no
CocoaPods install step and no `Podfile`. On a fresh checkout, the first
`flutter build ios --no-codesign` migrates `ios/Runner.xcodeproj` to Swift Package Manager and
resolves the packages, so run it before opening `ios/Runner.xcworkspace`. The CI and Apple
workflows enable Swift Package Manager with `flutter config --enable-swift-package-manager`
before `flutter pub get`.

## Running Tests

```bash
flutter test
```

The suite under `test/` is the regression gate and runs in CI.

### Integration test

`integration_test/app_test.dart` runs the real app against a real Hive database on an Android
emulator. CI runs it in the `Integration (Android)` job on every PR. Locally:

```bash
flutter test integration_test/app_test.dart -d <device-id>
```

### Store screenshots

`tool/store_screenshots_test.dart` is a screenshot generator, not a regression test. It renders the
store listing frames for five device sizes and writes PNGs to `assets/images/screenshots/`, which is
gitignored. Because it is outside `test/`, `flutter test` does not pick it up, and CI does not run
it. A widget test change can never be blocked by a screenshot diff.

Regenerate the store screenshots in one command:

```bash
flutter test tool/store_screenshots_test.dart --update-goldens
```

Treat the output as build artifacts: preview it locally, then copy the images into the store
listing. Do not commit them.

**Coverage:** measured on hand-written app code only (`lib/l10n/**` and generated sources are
stripped) and enforced at a 55% floor in CI:

```bash
flutter test --coverage --exclude-tags golden
tool/coverage_gate.sh coverage/lcov.info
```

## Architecture

- `lib/data/` - Local persistence and data sources
- `lib/l10n/` - Localization ARB files
- `lib/models/` - Data models
- `lib/providers/` - State management (Provider)
- `lib/services/` - Business logic and services
- `lib/theme/` - App theming
- `lib/widgets/` - Reusable UI components

## Code Style

- Run `dart fix --apply` before committing
- Run `flutter analyze` -- zero issues required
- Run `dart format lib/ test/` to auto-format
- Run `dart run tool/dcl_ratchet.dart` -- dart_code_linter findings are ratcheted against
  `tool/dcl_baseline.json`; a new finding fails CI. Burn the baseline down with refactors, not by
  running `--update`.

## Dependencies

Direct dependencies use caret ranges and `pubspec.lock` is committed. Patch and
minor updates are grouped and merged after green CI; majors need a manual
checklist: read the upstream changelog and migration notes, bump and resolve,
run the full gate, exercise the affected feature, and record the new version in
the table below. The flutter_quill upgrade runbook follows the same steps for
every major upgrade, and any unfinished upgrade is reverted with its migration.

## Dependency pinning

Packages pinned deliberately, with the reason:

| Package | Pinned version | Reason |
| --- | --- | --- |
| `flutter_quill` | ^11.6.0 | Editor and document model churn between majors; upgrades follow the migration runbook. |
| `dart_code_linter` | ^4.4.5 | CI-gated ratchet against `tool/dcl_baseline.json`, so its finding set must stay stable. |

## Localization

This app supports 31 locales via ARB files in `lib/l10n/`.

**Adding a new locale:**
1. Create `lib/l10n/app_{locale}.arb` (copy `app_en.arb` as a template)
2. Run `flutter gen-l10n` to regenerate localizations
3. Add the locale to `lib/data/locale_display_names.dart`

**Adding or changing a string:**
1. Add the key to `app_en.arb` first (it is the source of truth).
2. Add the same key to every other `app_*.arb`. If there is no translation
   yet, copy the English value: the checker reports these as untranslated, and
   a real translation can replace them later. Do not machine-translate.
3. Run `flutter gen-l10n`.
4. Run `dart run tool/check_l10n.dart`. It fails when an ARB key set differs
   from `app_en.arb`, when a key is never used in `lib/`, or when a locale has
   no display name, and it lists the keys that still carry the English text.

**Rules:**
- Always include all keys from `app_en.arb` (the source of truth)
- Do not modify generated `AppLocalizations` files directly
- Run `flutter gen-l10n` after any ARB change
- Keep `tool/check_l10n.dart` green; CI runs it before the tests

## Releasing

Releases are driven by release-please: merge the release PR and it bumps the
`pubspec.yaml` version and build number, creates the `vMAJOR.MINOR.PATCH` tag and
a draft GitHub Release. `release-please-config.json` sets `skip-changelog`, so
`CHANGELOG.md` stays the curated, user-facing source of truth and is never
replaced by release-please's commit list. The Release Please workflow runs with
the repository `GITHUB_TOKEN` and calls `.github/workflows/release.yml` in the
same run, which validates the tag, re-runs the CI checks on the tagged commit,
and uploads to the Play production track and the App Store by calling the
reusable store workflows. The GitHub Release stays a draft until both store
uploads succeed, then the release workflow publishes it. Google Play releases go
to review automatically when the upload finishes; Apple uploads the build and
localized release notes, submits the version for review, and releases it
automatically after approval. The release workflow also runs when a `v*` tag is
pushed or when it is dispatched from the Actions tab with a tag input. No PAT
secret is required. Because release-please uses `GITHUB_TOKEN`, GitHub holds the
release PR's CI run for owner approval; approve it in the Actions tab and wait
for green before merging the release PR.

Store listings are localized beside the release copy: App Store folders in
`ios/fastlane/metadata` hold `name.txt`, `subtitle.txt`, `description.txt`,
`keywords.txt`, `support_url.txt`, `privacy_url.txt` and `release_notes.txt`,
and Play folders in `android/fastlane/metadata/android` hold `title.txt`,
`short_description.txt`, `full_description.txt` and
`changelogs/<build>.txt`. Store copy lives in `release_notes.json` for every
locale (Play allows 500 characters); if `en-US` is omitted,
`tool/release_notes.dart` falls back to the newest `CHANGELOG.md` entry.
`dart run tool/release_notes.dart` regenerates the per-locale Play changelogs
and iOS release notes, and CI runs `dart run tool/release_notes.dart --check`
so stale or missing copy fails before release. `--check` also validates every
listing folder: required files must be non-empty, App Store fields must fit
their limits (name 30, subtitle 30, description 4000, keywords 100, release
notes 4000), Play fields must fit theirs (title 30, short description 80, full
description 4000), and no listing text may contain an em dash.

Each store can also be run on its own from the Actions tab with "Run workflow"
on `Google Play` (`.github/workflows/play.yml`) or `Apple`
(`.github/workflows/apple.yml`), against any branch or tag:

- `upload` (both, default `false`): `false` builds and signs without uploading,
  `true` publishes. A Play dry run still needs the upload keystore; an Apple dry
  run still needs `match` signing credentials.
- Google Play `track`: `internal` (default) or `production`. Play uploads the
  per-locale changelog for the build number from
  `android/fastlane/metadata/android/<locale>/changelogs/<build>.txt` and
  prunes locale folders that have no store listing in the Play Console (Play
  rejects changelogs for those languages).
- Apple `destination`: `testflight` (default) or `app-store`. `testflight` sets
  the en-US What to Test note; `app-store` uploads the localized `release_notes.txt`
  and metadata for every locale folder in `ios/fastlane/metadata`, creates any
  missing App Store localizations, submits the version for review and sets
  automatic release after approval. iOS metadata folders use App Store Connect
  locale shortcodes (`zh-Hans`, `es-MX`, `hi`, `id`, `vi`, ...); Play locale
  codes map to them in `iosLocaleFor` inside `tool/release_notes.dart`. To add
  a new language, add the matching folder with its listing files under both
  metadata trees and a `release_notes.json` entry; the next Apple upload
  creates or updates the App Store localization.

Put the publishing secrets in a `Release` environment (Settings ->
Environments). Secret names:

- Android: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, `KEY_ALIAS`,
  and `PLAY_SERVICE_ACCOUNT_KEY` (only needed when `upload` is true).
- iOS signing and upload: `TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`,
  `ASC_KEY_CONTENT` (the App Store Connect API key `.p8`, raw or base64). The
  iOS lane uses Xcode automatic signing with the API key; no `match` repo is
  needed.

Locally, the upload keystore is configured in android/key.properties (`storeFile`,
`storePassword`, `keyAlias`, `keyPassword`) or the matching `KEYSTORE_PATH`,
`KEYSTORE_PASSWORD`, `KEY_ALIAS` and `KEY_PASSWORD` environment variables; there
is no debug-key fallback. Gradle resolves `storeFile` relative to `android/app/`,
so `../upload-keystore.jks` means a keystore at android/upload-keystore.jks.
`release_notes.json` is the single source of store changelog copy. Re-audit the
iOS privacy manifest (`ios/Runner/PrivacyInfo.xcprivacy`), which declares the
required-reason codes `C617.1` and `CA92.1` and must keep
`ITSAppUsesNonExemptEncryption` false, and the Play Data safety form on every
dependency bump.

### Release checklist

Before merging a release PR:

1. Add or refresh the curated `CHANGELOG.md` entry for the target version. The
   in-app What's new page is generated from this file with
   `dart run tool/build_changelog.dart`.
2. Update `release_notes.json` for the target version in all store locales
   (Play limit 500 characters). Include an explicit `en-US` entry when the
   changelog is longer than 500 characters; otherwise `en-US` is generated from
   the newest changelog entry. Keep the localized listing copy in
   `ios/fastlane/metadata` and `android/fastlane/metadata/android` within each
   store's limits.
3. Run `dart run tool/build_changelog.dart`,
   `dart run tool/release_notes.dart`,
   `dart run tool/release_notes.dart --check`, and the full CI gate locally.
4. Push any changelog or release-note edits to `main` and let Release Please
   refresh its PR, then merge the release PR once CI is green. Release Please
   bumps `pubspec.yaml`, tags `vX.Y.Z` and creates a draft GitHub Release.
5. Merging the release PR starts the release workflow, which builds and uploads
   automatically: Google Play gets the production release with localized notes
   (Play review then publishes it) and the App Store gets the build with
   localized release notes, a review submission, and automatic release after
   Apple approves. The GitHub Release is published only after both store uploads
   succeed. No manual store steps or environment approvals are required.
6. If `release-please-config.json` pinned `release-as` for this version, remove
   it after the release PR merges so later versions use normal semver bumps.

## Release Screenshots

Store screenshots are generated by the screenshot tool. Run locally to preview
and regenerate:

```bash
flutter test tool/store_screenshots_test.dart --update-goldens
```

The images are written to `assets/images/screenshots/`, which is gitignored and
not committed. There are four workflows: `.github/workflows/ci.yml` runs
`flutter analyze` and the test suite on every push and pull request,
`.github/workflows/release.yml` builds and publishes a tagged release through
the reusable `.github/workflows/play.yml` and `.github/workflows/apple.yml`
store workflows; none of them generates release screenshots.

## Security

Do not open a public issue for a vulnerability. Report it privately through
GitHub's [private vulnerability reporting](https://github.com/teamsuperpanda/fox/security/advisories/new).
Security fixes ship on the latest 3.x release; 2.x is unsupported. Expect an
acknowledgement within 72 hours, triage within 7 days, and a fix or mitigation
plan within 30 days for high and critical issues.

## Pull Request Process

1. Create a feature branch from `v3`
2. Make your changes
3. Ensure `flutter analyze` and `flutter test --exclude-tags golden` pass
4. Update tests if adding functionality
5. Submit a PR against `v3` with a clear description
