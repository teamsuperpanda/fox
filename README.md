<p align="center">
  <img src="assets/images/icon/icon.png" width="80" alt="Fox List">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License"></a>
  <img src="https://img.shields.io/badge/Dart-3.14+-blue?logo=dart" alt="Dart">
  <img src="https://img.shields.io/badge/Flutter-3.50.4-blue?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/github/last-commit/teamsuperpanda/fox" alt="Last commit">
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.teamsuperpanda.fox"><img src="https://img.shields.io/badge/Google%20Play-414141?logo=google-play&logoColor=white" alt="Google Play"></a>
  <a href="https://apps.apple.com/app/fox-list/id1625597940"><img src="https://img.shields.io/badge/App%20Store-0D96F6?logo=apple&logoColor=white" alt="App Store"></a>
</p>

**Local-first notes. No account. No cloud. No internet permission.** Fox List is a notes app for Android and iOS.

Fox List keeps your notes on your device and nothing else. There is no signup, no sync and no telemetry. The source is on [GitHub](https://github.com/teamsuperpanda/fox) under the [MIT license](LICENSE).

Built by [Team Super Panda](https://www.teamsuperpanda.com).

---

## What it does

Fox List is what happens when you strip a notes app down to what actually matters: writing, organising and finding things fast.

- **Rich text** - bold, italic, bullet lists, ordered lists, note colours. No markdown syntax to remember.
- **Folders and tags** - pin, tag and file notes, then filter the list by folder.
- **Search** - find any note in seconds, even with hundreds of them.
- **Dark mode** - follows the system light/dark setting, with a session-only
  toggle and ten accent colours. Your choice resets when you reopen the app.
- **Reminders** - set a local reminder on any note; tapping it opens the note. No server and no network permission.
- **32 locales** - including regional variants such as Brazilian Portuguese, with a searchable language picker.
- **Offline-first** - it is a local app that happens to have an editor. Your notes live on your device, always available, no signal required.
- **No accounts** - download it and start typing. There is no signup screen.
- **No internet permission** - the release manifest does not request `android.permission.INTERNET`. The debug and profile builds add it for the Flutter tool, but the shipped app cannot reach the network.

Fox List has no accounts and no telemetry, and the release build has no network permission. Device backups (Android Auto Backup and iCloud/iTunes) exclude the app database.

---

## Security

Found a vulnerability? Report it privately through [GitHub private vulnerability reporting](https://github.com/teamsuperpanda/fox/security/advisories/new), not in a public issue.

---

## Tech

| Layer | Choice |
|---|---|
| UI | Flutter with Provider |
| Storage | Hive (local, no server) |
| Editor | Flutter Quill |
| L10n | ARB + `flutter gen-l10n` |
| Fonts | Inter (bundled, no network calls) |
| Tests | `flutter_test`, integration tests |

No backend. No sync. No analytics. No app data leaves your device.

---

## Run it

Requirements: the Flutter version pinned in `.fvmrc`, with the Dart SDK bundled with it. The
committed `pubspec.lock` needs Dart 3.14 or newer.

```bash
git clone https://github.com/teamsuperpanda/fox.git
cd fox
flutter pub get
flutter gen-l10n
flutter run
```

Hive adapters are handwritten, so there is no `build_runner` step and no
`*.g.dart` files to generate. The localization output is committed.

### Tests

```bash
flutter test --coverage --exclude-tags golden
```

The `test/` suite is the regression gate and runs in CI. Store screenshots are
generated separately by `tool/store_screenshots_test.dart` and are not
committed.

---

## Share sheet

Fox List appears in the Android and iOS share sheets for text and links. Sharing
opens the note editor prefilled: the shared text becomes the body, each shared
item goes on its own line, and the first line becomes the title. If you
change nothing, nothing is saved until you press save. Once you edit the draft,
it is saved automatically, like any other note. The editor also offers "Add to existing note" to
append the shared text to a note you already have.

---

## Deep links

Fox List registers the `fox://` URL scheme on Android and iOS, so Shortcuts, Tasker,
widgets and any other app that can open a URL can drive it.

| Link | Opens |
|---|---|
| `fox://new` | A new note in the editor |
| `fox://note/<id>` | The note with that id, or a "Note not found" message when it is gone |
| `fox://search` | The note list with the search field open |
| `fox://pinned` | The note list filtered to pinned notes |

Long-pressing the Fox List app icon also offers New note, Search and Pinned. Those
shortcuts use the same routes, so they open the same screens from a cold start
or while the app is running. Android labels are resource strings in
`android/app/src/main/res/values/strings.xml`; iOS shortcut titles are in
`Info.plist` and can be localized with `InfoPlist.strings`.

The id is the note's internal UUID: the one in `fox-backup.json` inside an
export, so a backup carries the ids that `fox://note/<id>` expects. Anything
else in a link is ignored, so a typo opens nothing rather than the wrong note.
Verified `https://` links are not configured, because the project has no domain
to verify against.

---

## Home-screen widgets

Fox List ships a home-screen widget on Android and iOS with a quick-capture button
and a short list of pinned or recent notes. Quick capture opens a new note in
the editor through `fox://new`; tapping a note opens it through
`fox://note/<id>`. Widgets read a small snapshot the app writes when notes,
pinned state, theme or language change; they never touch the Hive database, and
they add no network access.

---

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md), then look for
[good first issues](https://github.com/teamsuperpanda/fox/labels/good%20first%20issue).

---

## License

The code is [MIT licensed](LICENSE), copyright 2026 Team Super Panda. Use it,
modify it and redistribute it, including commercially, as long as the copyright
notice is kept.

The Fox List name, logo and brand assets are proprietary and are not covered by
the code license: they may only be used as part of the Fox List application. That
includes the platform copies of the icons and launch images under `android/`
and `ios/`.

Fox List was relicensed from PolyForm Noncommercial 1.0.0 to MIT in 2026.
