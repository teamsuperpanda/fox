# Contributing

Contributions are welcome! Please follow these guidelines.

## Prerequisites

- Flutter SDK (stable channel)
- Dart (included with Flutter SDK)

## Setup

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

> `*.g.dart` files are gitignored -- you must run code generation before building.

## Running Tests

**Fast tests (no golden comparisons):**
```bash
flutter test --exclude-tags golden
```

**Golden screenshot tests:**
```bash
flutter test test/golden_test.dart
```

**Update golden screenshots (after intentional UI changes):**
```bash
flutter test test/golden_test.dart --update-goldens
```

Golden test failures with small pixel diffs? Regenerate with `--update-goldens` and commit the new goldens.

### Test fixtures

Hive tests never write into the repository. `createHiveTestDir()` (in `test/test_helpers.dart`)
makes a directory under the system temp directory, and `deleteHiveTestDir()` closes Hive, removes
only that directory and leaves the tree untouched. CI runs `git status --porcelain` after the tests
and fails if a test modified a tracked file.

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
minor updates are grouped and merged after green CI; majors need the manual
checklist. The policy, the release checklist and the flutter_quill upgrade
runbook live in [docs/DEPENDENCIES.md](docs/DEPENDENCIES.md).

## Localization

This app supports 31 locales via ARB files in `lib/l10n/`.

**Adding a new locale:**
1. Create `lib/l10n/app_{locale}.arb` (copy `app_en.arb` as a template)
2. Run `flutter gen-l10n` to regenerate localizations
3. Add the locale to any locale picker UI

**Rules:**
- Always include all keys from `app_en.arb` (the source of truth)
- Do not modify generated `AppLocalizations` files directly
- Run `flutter gen-l10n` after any ARB change

## Releasing

Releases are tag driven. See [docs/ANDROID_SIGNING.md](docs/ANDROID_SIGNING.md)
for the upload keystore setup used by release builds, and
[docs/PRIVACY.md](docs/PRIVACY.md) for the iOS privacy manifest, the Play Data
safety notes and the release checklist item to re-audit both on every dependency
bump.

## Release Screenshots

Store screenshots are auto-generated via golden tests. Run locally to preview:

```bash
flutter test test/golden_test.dart --update-goldens
```

The `release_screenshots.yml` workflow copies generated goldens to Android/iOS Fastlane metadata on release commits. Generated images live in `assets/images/screenshots/`.

## Security

Do not open a public issue for a vulnerability. Report it privately through
GitHub's [private vulnerability reporting](https://github.com/teamsuperpanda/fox/security/advisories/new).
See [SECURITY.md](SECURITY.md) for the supported versions, response times, scope
and the threat model.

## Pull Request Process

1. Create a feature branch from `main`
2. Make your changes
3. Ensure `flutter analyze` and all tests pass
4. Update tests if adding functionality
5. Submit a PR with a clear description
