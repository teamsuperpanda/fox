<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/images/github/banner.png">
  <img src="assets/images/github/banner.png" alt="Fox">
</picture>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-PolyForm%20Noncommercial-blue" alt="License"></a>
  <img src="https://img.shields.io/badge/Dart-3.6+-blue?logo=dart" alt="Dart">
  <img src="https://img.shields.io/github/last-commit/teamsuperpanda/fox" alt="Last commit">
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.teamsuperpanda.fox"><img src="https://img.shields.io/badge/Google%20Play-414141?logo=google-play&logoColor=white" alt="Google Play"></a>
  <a href="https://apps.apple.com/app/fox-list/id1625597940"><img src="https://img.shields.io/badge/App%20Store-0D96F6?logo=apple&logoColor=white" alt="App Store"></a>
</p>

**Local-first notes. No account. No cloud. No internet permission.** Fox is free on Android.

Fox is a notes app with rich text, folders, search, dark mode and 31 languages. Your notes live on your device and the release build requests no internet permission, so there is nothing to sign in to and nothing to sync. The source is on [GitHub](https://github.com/teamsuperpanda/fox) under the [PolyForm Noncommercial 1.0.0 licence](LICENSE).

<p align="center">
  <a href="https://codecov.io/gh/teamsuperpanda/fox"><img src="https://codecov.io/gh/teamsuperpanda/fox/branch/main/graph/badge.svg" alt="App-only coverage"></a>
</p>

Built by [Team Super Panda](https://www.teamsuperpanda.com).

> **v3.0 is in development on `main`.** New work and fixes target `main`; the next release is 3.0.0.

---

## What it does

Fox is what happens when you strip a notes app down to what actually matters: writing, organising, and finding things fast.

- **Rich text**: bold, italic, bullet lists, ordered lists, note colours. No markdown syntax to remember.
- **Folders and tags**: pin, tag and file notes, then filter the list by folder.
- **Search**: find any note in seconds, even with hundreds of them.
- **Dark mode**: light and dark themes with ten accent colours.
- **31 languages**: English plus 30 translations, with a searchable language picker.
- **Offline-first**: it's a local app that happens to have an editor. Your notes live on your device, always available, no signal required.
- **No accounts**: download it and start typing. There is no signup screen.
- **No internet permission**: the release manifest does not request `android.permission.INTERNET`. The debug and profile builds add it for the Flutter tool, but the shipped app cannot reach the network.

---

## Tech

Fox is a Flutter app with a deliberately simple stack:

| Layer | Choice |
|---|---|
| UI | Flutter with Provider |
| Storage | Hive (local, no server) |
| Editor | Flutter Quill |
| Fonts | Inter (bundled, no network calls) |

No backend. No sync. No analytics. No app data leaves your device, and device
backups (Android Auto Backup and iCloud/iTunes) exclude the app database.
Android sets `android:allowBackup="false"`; iOS excludes the app data directories
from backups.

---

## Run it

```bash
git clone https://github.com/teamsuperpanda/fox.git
cd fox
flutter pub get
flutter run
```

### Tests

```bash
flutter test --coverage
```

---

## Deep links

Fox registers the `fox://` URL scheme on Android and iOS, so Shortcuts, Tasker,
widgets and any other app that can open a URL can drive it.

| Link | Opens |
|---|---|
| `fox://new` | A new note in the editor |
| `fox://note/<id>` | The note with that id, or a "Note not found" message when it is gone |
| `fox://search` | The note list with the search field open |

The id is the note's internal UUID: the one in `fox-backup.json` inside an
export. Anything else in a link is ignored, so a typo opens nothing rather than
the wrong note. Verified `https://` links are not configured, because the
project has no domain to verify against.

---

## Security

Fox stores your notes on your device and sends nothing anywhere. Found a
vulnerability? Report it privately through
[GitHub private vulnerability reporting](https://github.com/teamsuperpanda/fox/security/advisories/new),
not in a public issue.

---

## License

The code is [PolyForm Noncommercial 1.0.0](LICENSE): free for personal and other
noncommercial use, not for commercial use or resale. The source lives at
[github.com/teamsuperpanda/fox](https://github.com/teamsuperpanda/fox).

The Fox name, logo and brand assets are proprietary and are not covered by the code licence: they may only be used as part of the Fox application.
