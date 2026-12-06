# Contributing to Fox

Thanks for helping. Fox is a small, local-first notes app and the codebase is
deliberately simple, so a useful contribution is usually a short one.

By taking part you agree to the [Code of Conduct](CODE_OF_CONDUCT.md). Security
issues go through [SECURITY.md](SECURITY.md), never a public issue.

## Before you start

- Search the [issues](https://github.com/teamsuperpanda/fox/issues) and
  [pull requests](https://github.com/teamsuperpanda/fox/pulls) first.
- Ask in [Discussions Q&A](https://github.com/teamsuperpanda/fox/discussions/categories/q-a)
  if you are not sure an idea fits.
- Open an issue before a large change. Small fixes and docs can go straight to a
  pull request.
- New here? The [`good first issue`](https://github.com/teamsuperpanda/fox/labels/good%20first%20issue)
  label marks issues that are self-contained and have clear acceptance criteria.

## Prerequisites

- Flutter SDK (stable channel)
- Dart (included with Flutter SDK)

## Setup

```bash
git clone https://github.com/teamsuperpanda/fox.git
cd fox
flutter pub get
flutter run
```

> Hive adapters in `lib/models/` are handwritten. There is no `build_runner` step
> and no `*.g.dart` files to generate.

## Running Tests

```bash
flutter test
```

The suite under `test/` is the regression gate and runs in CI.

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

`ARCHITECTURE.md` explains the layers and where code belongs. Read it before
adding a service or a provider.

## Code Style

- Run `dart fix --apply` before committing
- Run `flutter analyze` -- zero issues required
- Run `dart format lib/ test/` to auto-format
- Run `dart run tool/dcl_ratchet.dart` -- dart_code_linter findings are ratcheted against
  `tool/dcl_baseline.json`; a new finding fails CI. Burn the baseline down with refactors, not by
  running `--update`.
- Follow the existing layer boundaries: `widgets/` has no business logic,
  `services/` has no UI, `models/` stay pure data.
- Prefer the smallest change that solves the problem. No speculative abstraction.
- Use `AppLocalizations` for text, `AppTheme` for colour and typography, and the
  existing providers for state.
- No em dashes in user-facing text or comments.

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

Releases are tag driven. See [docs/ANDROID_SIGNING.md](docs/ANDROID_SIGNING.md)
for the upload keystore setup used by release builds, and
[docs/PRIVACY.md](docs/PRIVACY.md) for the iOS privacy manifest, the Play Data
safety notes and the release checklist item to re-audit both on every dependency
bump.

## Releasing

Releases are tag driven. See [docs/RELEASING.md](docs/RELEASING.md) for the tag
format, the `release_notes.json` to store changelog flow, and the required
secrets.

## Release Screenshots

Store screenshots are generated by the screenshot tool. Run locally to preview
and regenerate:

```bash
flutter test tool/store_screenshots_test.dart --update-goldens
```

The images are written to `assets/images/screenshots/`, which is gitignored and
not committed. There is no release screenshot workflow; `ci.yml` is the only
workflow in the repository.

## Branches, commits and pull requests

- Branch from `main`, the current development branch, and open pull requests
  against `main`.
- One logical change per pull request. Keep unrelated refactors out.
- Commit messages follow conventional commits: `feat:`, `fix:`, `docs:`,
  `chore:`, `test:`, `refactor:`, with an optional scope, for example
  `fix(editor): keep cursor position after save`. Reference the issue number in
  the body when one exists.
- Update the tests when you add functionality, and make sure `flutter analyze`
  and `flutter test --exclude-tags golden` pass.
- Fill in the pull request template. Say what changed, why, and how you tested
  it. Add a screenshot or recording for UI changes, and note new strings for
  translators.

CI must be green before review. A maintainer merges; do not merge your own pull
request or push to `main` directly.

## Security

Do not open a public issue for a vulnerability. Report it privately through
GitHub's [private vulnerability reporting](https://github.com/teamsuperpanda/fox/security/advisories/new).
See [SECURITY.md](SECURITY.md) for the supported versions, response times, scope
and the threat model.

## Licensing of contributions

Fox code is [PolyForm Noncommercial 1.0.0](LICENSE) licensed. By opening a pull
request you agree that your contribution is licensed under the same terms. The
Fox name, logo and brand assets are proprietary and are not covered by that
licence, see [ASSETS-LICENSE.md](ASSETS-LICENSE.md). Do not add assets you do not
have the right to license.
