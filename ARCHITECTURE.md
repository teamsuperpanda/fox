# Architecture Overview

A map of the Fox codebase, kept in step with the tree. If a change adds, removes
or moves a module, a box, a dependency or a documented command, update this file
in the same pull request.

## 1. Project Structure

```
fox/
├── lib/                    # Application source
│   ├── main.dart           # Entry point, DI wiring, splash and app shell
│   ├── home_page.dart      # Note list with search, FAB and folder filter
│   ├── note_detail_page.dart # Note editor with Flutter Quill
│   ├── data/
│   │   └── locale_display_names.dart # Native language names for the locale picker
│   ├── l10n/               # 31 ARB files and generated AppLocalizations
│   ├── models/
│   │   ├── note.dart       # Note model, Quill Delta JSON content
│   │   ├── folder.dart     # Folder model
│   │   ├── settings.dart   # Settings model
│   │   ├── note_colors.dart # 9 pre-defined note highlight colors
│   │   └── *_adapter.dart  # Handwritten Hive TypeAdapters (note, folder, settings)
│   ├── providers/           # ChangeNotifier providers (theme, locale)
│   │   ├── theme_provider.dart
│   │   └── locale_provider.dart
│   ├── services/            # Business logic layer
│   │   ├── notes_controller.dart   # Controller state, composes NotesQuery for filter and sort
│   │   ├── notes_query.dart        # Pure query layer: folder filter, search, pinned-first, sort order
│   │   ├── repository_hive.dart    # Hive implementation of NoteAndFolderRepository
│   │   ├── storage_service.dart    # Hive init, adapter registration, box opening
│   │   ├── settings_service.dart   # Persisted settings CRUD via Hive
│   │   ├── box_names.dart          # Hive box name constants
│   │   └── constants.dart          # Locale helpers, app constants
│   ├── theme/               # Material 3 light/dark theme with dynamic accent
│   │   └── app_theme.dart
│   └── widgets/             # Reusable UI widgets
│       ├── note_list.dart          # Dismissible note list with search highlighting
│       ├── dialogs.dart            # Delete confirmation, undo snackbar
│       ├── empty_state.dart        # Empty state widget
│       ├── folders_dialog.dart     # Folder management dialog
│       ├── language_picker_dialog.dart # Language selector with search
│       └── view_options_sheet.dart # Bottom sheet: sort, view, accent, language
├── test/                   # Unit and widget tests (~25 test files)
│   ├── store_frame.dart            # Store listing screenshot frame widget
│   ├── test_helpers.dart           # MemoryRepo, MockRepository
│   └── hive_*/                     # never written; fixtures live in temp dirs
├── tool/                   # Development tools
│   ├── ci_test.sh          # CI test script
│   └── store_screenshots_test.dart # Store screenshot generator (not run by flutter test)
├── flutter_test_config.dart # Font preloading, tolerant golden comparator
├── integration_test/       # Smoke tests
│   └── app_test.dart
├── assets/                 # Static assets
│   ├── fonts/              # Inter font family (4 weights)
│   └── images/             # Icons, launch screen branding, GitHub banner
├── android/                # Android platform files (Gradle, Fastlane, res)
├── ios/                    # iOS platform files (Xcode, Fastlane, Runner)
├── pubspec.yaml            # Project manifest
├── analysis_options.yaml   # very_good_analysis + dart_code_linter
├── l10n.yaml               # Localization config
└── README.md, CONTRIBUTING.md, ARCHITECTURE.md
```

There is no `web/` directory in the repository. `.gitignore` ignores `web/`
because it is local Flutter output only, and web is not a supported target.

## 2. High-Level System Diagram

```
[User] <--> [Flutter App (Hive)]
                  |
                  No backend. No cloud. No accounts.
                  All data stays on device.
```

Hive (key-value NoSQL) is the sole authoritative store. The app is offline-first
with no sync, no accounts and no cloud dependency.

## 3. Core Components

### 3.1. Flutter App

**Name:** Fox

**Description:** A simple, local-first notes app with rich text editing. Supports folders, search, dark mode and 31 locales. Zero cloud dependency.

**Technologies:** Flutter, Dart 3.6+, Provider, hive_ce, Flutter Quill

**Platforms and distribution:** Android and iOS, through Google Play and the App
Store. Release builds are produced by CI and the platform toolchains.

### 3.2. Data Layer

**Name:** Hive Storage

**Description:** Three Hive boxes (`notes_db`, `folders_db`, `settings_db`) with
handwritten TypeAdapters. There is no `build_runner` step and no `*.g.dart`
files. Note content is stored as Quill Delta JSON.

**Technologies:** Hive, Hive Flutter

**Storage boxes:**

- `notes_db`: Note objects (UUID key, Quill Delta content, pinned, tags, folderId,
  colour, timestamps)
- `folders_db`: Folder objects (UUID key, name, timestamps)
- `settings_db`: a single Settings object (theme, locale, view preferences, sort,
  accent colour)

**Startup resilience:** `StorageService.init` opens `notes_db` and `folders_db` before `settings_db`; a settings failure falls back to in-memory defaults. Each record is read individually, so one record stored under the wrong type is skipped and counted (`NotesController.unreadableNotes`) instead of aborting the load. A corrupt frame (CRC mismatch) is truncated by Hive when the box opens, so it never reaches that skip and the record is lost rather than counted. A failed init leaves the service uninitialised, and `FoxRoot` re-runs the whole startup from the failure screen's Retry button.

### 3.3. Rich Text Editor

**Name:** Flutter Quill integration

**Description:** A Quill Delta-based editor embedded in `NoteDetailPage`, with
bold, italic, bullet and ordered lists and a formatting toolbar.

**Technologies:** flutter_quill ^11.6.0

### 3.4. State Management

**Name:** Provider (ChangeNotifier)

**Description:** Three ChangeNotifiers:

- `ThemeProvider`: theme mode and accent colour
- `LocaleProvider`: language override, persisted in the `settings_db` Hive box
  through `SettingsService`
- `NotesController`: notes business logic (sort, filter, search, CRUD)

**Technologies:** provider ^6.1.5

### 3.5. Theme Engine


**Name:** AppTheme

**Description:** Material 3 light and dark themes with a dynamic accent colour.
A single `AppTheme` class exposes `light(Color)` and `dark(Color)`. Ten accent
colours are defined in `models/note_colors.dart`.

**Technologies:** Material 3, `ThemeData`, the bundled Inter font family. There
is no `google_fonts` dependency and no runtime font download.

### 3.6. Export and Import

**Description:** `FoxExporter` writes a `fox-export-YYYYMMDD-HHMM.zip` containing `fox-backup.json`, a `markdown/<folder>/<title>.md` tree and a `README.txt`. The JSON envelope is versioned (`format: fox-backup`, `schemaVersion: 1`) and carries notes, folders and settings plus a manifest of counts, so a partial archive is detectable. Markdown files start with YAML front matter and open without Fox installed.

**Technologies:** `archive` (zip), `share_plus` (OS share sheet), `path_provider` (exports directory). The codec lives in `lib/services/export/` and has no Flutter plugin dependency, so it is unit tested directly.

**Encrypted export:** the optional "Encrypt export" switch asks for a passphrase and writes `fox-export-YYYYMMDD-HHMM.foxenc` instead of a zip. The container is PBKDF2-HMAC-SHA256 (120000 iterations, 16-byte random salt) deriving an AES-256-GCM key with a fresh 12-byte nonce per export (`lib/services/export/export_encryption.dart`, via the pure-Dart `cryptography` package). The passphrase is never stored and there is no recovery. See section 8 for why the Hive boxes themselves are not encrypted.


## 4. Module Boundary Convention

- **`widgets/`**: reusable UI components. No business logic.
- **Pages** (`home_page.dart`, `note_detail_page.dart`): full-screen pages that
  compose widgets and may use providers and services.
- **`providers/`**: ChangeNotifier providers for theme and locale state.
- **`services/`**: business logic and data access. `NotesController` is the
  central notes state holder (also a ChangeNotifier).
- **`models/`**: pure data models with handwritten Hive adapters. No Flutter
  widgets, no Hive box access.

**Dependency rule:** `widgets/` never imports pages. Pages may import `widgets/`,
`providers/` and `services/`. `services/` may import `models/`. `models/` imports
no app code above it.

## 5. Data Stores

### 5.1. Primary Database

**Name:** Hive

**Type:** Key-value NoSQL (embedded)

**Purpose:** Authoritative store for all app data. Never bypassed.

**Key Boxes:** `notes_db`, `folders_db`, `settings_db`

**Version:** `hive_ce` 2.x / `hive_ce_flutter` 2.x (the maintained fork of
Hive 2). Migrated from `hive` 2.2.3 / `hive_flutter` 1.1.0 with box names,
adapter `typeId`s and field indices unchanged, so boxes written by 2.1.1 open
as-is; `test/hive_ce_migration_test.dart` reads a committed 2.1.1 fixture to
prove it.

## 6. External Integrations / APIs

None. There are no network requests, no analytics and no telemetry at runtime.

## 7. Deployment and Infrastructure

- **CI:** GitHub Actions, `.github/workflows/ci.yml` (format check, analyze, tests)
- **Platforms:** Android, iOS
- **Code generation:** localization only (`flutter gen-l10n`). Hive adapters are
  handwritten.
- **Distribution:** Google Play, Apple App Store

## 8. Security Considerations

- **Data at rest:** Stored locally in Hive boxes via path_provider. No encryption.
- **Encrypted exports:** `lib/services/export/export_encryption.dart` wraps an export zip in a PBKDF2 + AES-256-GCM container keyed by a user passphrase. The passphrase is never stored; a lost passphrase means an unreadable backup, and the UI says so before encrypting.
- **Backups:** the iOS app excludes its Documents and Application Support
  directories from device backups (`NSURLIsExcludedFromBackupKey`), and Android
  sets `android:allowBackup="false"`.
- **Network:** No network requests, no telemetry, no analytics. The Android
  release manifest requests no `INTERNET` permission; the debug and profile
  manifests add it for the Flutter tool.
- **iOS privacy manifest:** `ios/Runner/PrivacyInfo.xcprivacy` declares the
  required-reason APIs in use (file timestamp, user defaults), no
  tracking and no collected data.

### At-rest encryption decision (not implemented)

Hive supports AES-256-CBC boxes (`HiveAesCipher` with a 32-byte key). That was evaluated and deferred, for these reasons:

- **Key custody is the hard part.** The key would live in `flutter_secure_storage` (Keychain / Keystore). Uninstall, keystore reset or a device migration without the keystore backup would leave the box unreadable, which is exactly the permanent data loss this feature exists to prevent. A user passphrase would avoid that but makes every cold start depend on typing one.
- **Cold-start cost.** Hive decrypts each frame on read, and startup currently reads every record to build the list. That adds per-record AES work to the one path that must stay under two seconds for large libraries. No device measurement has been taken in this environment, so the cost is unquantified; it must be benchmarked before adoption.
- **Migration.** `Hive.openBox(encryptionCipher:)` only applies at box creation. Encrypting an existing library needs a rewrite into a new box (read plain, write encrypted, swap atomically, keep a rollback copy) plus a path for downgrades and for exports whose key no longer exists.

Decision: keep the boxes plain for now and ship encrypted *exports*, which cover the "backup leaked from cloud storage" risk without a key-management trap. Revisit at-rest encryption with measured startup numbers and a key-recovery story; the export container in `export_encryption.dart` is the reference for the primitive choice (PBKDF2-HMAC-SHA256 120000 iterations, AES-256-GCM, random salt and nonce).

## 9. Development and Testing

- **Testing:** `flutter_test` for unit and widget tests (25 test files). Store screenshots are generated by `tool/store_screenshots_test.dart`, a screenshot tool that is not part of the test gate. Integration smoke tests.
- **Linting:** `very_good_analysis` + `dart_code_linter`
- **Localization:** ARB-based (`l10n.yaml`, 31 ARB files, 31 supported locales)
- **CI Script:** `tool/ci_test.sh` runs `flutter test`

## 10. Future Considerations

- Named routing as pages grow beyond the current two screens
- Search improvements: full-text search across all notes, with ranking and filters
- Wider dialog and form interaction test coverage

## 11. Project Identification

**Project Name:** Fox

**Version:** 2.1.1 (build 20)

**Repository URL:** https://github.com/teamsuperpanda/fox

**License:** PolyForm Noncommercial 1.0.0 for the code; the Fox name and brand
assets are proprietary and not covered by that licence.

**Date of Last Update:** 2026-12-06

## 12. Glossary

**Hive:** fast key-value database for Flutter and Dart

**Provider:** state management library built on ChangeNotifier and InheritedWidget

**Flutter Quill:** rich text editor based on the Quill Delta format

**ChangeNotifier:** observable object that notifies listeners of state changes

**Delta:** JSON-based rich text format used by the Quill editor
