# Architecture Overview

A map of the Fox List codebase, kept in step with the tree. If a change adds, removes
or moves a module, a box, a dependency or a documented command, update this file
in the same pull request.

## 1. Project Structure

```
fox/
├── lib/                    # Application source
│   ├── main.dart           # Entry point, DI wiring, splash and app shell
│   ├── home_page.dart      # Note list with search, FAB and folder filter, plus the tablet two pane layout
│   ├── note_detail_page.dart # Note editor page: composes the widgets below
│   ├── about_page.dart     # About screen: version, licence, links, licence registry
│   ├── settings_page.dart   # Full-screen settings, composed from task sections
│   ├── trash_page.dart      # Trash: restore, permanent delete, empty, 30-day note
│   ├── archive_page.dart    # Archived notes: restore or open to edit
│   ├── welcome_gate.dart    # Shows the home page and the first-run welcome once
│   ├── data/
│   │   └── locale_display_names.dart # Native language names for the locale picker
│   ├── editor/             # Editor state and Quill-facing helpers
│   │   ├── quill_codec.dart        # Note content to and from Quill documents
│   │   ├── note_editor_session.dart # Editor draft state, autosave and save
│   │   └── note_editor_styles.dart # Editor text styles and note colour tint
│   ├── l10n/               # 31 ARB files and generated AppLocalizations
│   ├── models/
│   │   ├── note.dart       # Note model, Quill Delta JSON content
│   │   ├── folder.dart     # Folder model
│   │   ├── changelog_entry.dart # Changelog entry and group model
│   │   ├── settings.dart   # Settings model
│   │   ├── note_colors.dart # 9 pre-defined note highlight colors
│   │   └── *_adapter.dart  # Handwritten Hive TypeAdapters (note, folder, settings)
│   ├── providers/           # ChangeNotifier providers (theme, locale)
│   │   ├── theme_provider.dart
│   │   └── locale_provider.dart
│   ├── services/            # Business logic layer
│   │   ├── notes_controller.dart   # Note list state, composes query, mutations and preferences
│   │   ├── notes_query.dart        # Pure query layer: folder filter, search, pinned-first, sort order
│   │   ├── notes_mutations.dart    # Note writes, undo stacks, attachment ref counts
│   │   ├── standalone_tags.dart    # Tags added in the manager that no note carries yet
│   │   ├── changelog.dart          # Changelog version ordering and lookup helpers
│   │   ├── changelog_data.dart     # Generated changelog data (do not edit by hand)
│   │   ├── archive_mutations.dart  # Archive and restore writes
│   │   ├── folder_mutations.dart   # Folder writes, nesting and the folder delete undo
│   │   ├── haptics.dart            # Light haptic tap behind the haptics setting
│   │   ├── view_preferences.dart   # View preferences and the selected folder and tag
│   │   ├── repository_hive.dart    # Hive implementation of NoteAndFolderRepository
│   │   ├── storage_service.dart    # Hive init, adapter registration, box opening
│   │   ├── box_source.dart         # Injected access to the opened boxes for feature code
│   │   ├── settings_service.dart   # Persisted settings CRUD via Hive
│   │   ├── image_store.dart        # Conditional export: IO or web image store
│   │   ├── image_store_io.dart     # Attachments directory: save, sweep, resolve
│   │   ├── image_store_stub.dart   # Web no-op image store
│   │   ├── storage_usage.dart      # On-disk size of the boxes and attachments
│   │   ├── export/                 # Zip export and JSON import: envelope, codecs
│   │   ├── note_export.dart        # Share a note as Markdown, plain text or HTML
│   │   ├── box_names.dart          # Hive box name constants
│   │   ├── app_info.dart           # App identity, store URLs, runtime version via package_info_plus
│   │   ├── note_links.dart         # Link launch policy: confirm non-web schemes, report failures
│   │   ├── deep_links.dart         # fox:// route parser, shortcut ids and the resolved action
│   │   ├── deep_link_source.dart    # OS links (intents, iOS shortcuts) as one stream
│   │   ├── share_capture.dart      # Share-sheet payload parser and prefilled note draft
│   │   ├── share_source.dart       # Share-sheet payloads from the Android activity and iOS app
│   │   ├── widget_snapshot.dart    # Home-screen widget snapshot model and builder
│   │   ├── widget_sync.dart        # Debounced snapshot sync to Android and iOS widgets
│   │   ├── reminder_policy.dart    # Pure 14-day window, ordering and pending cap
│   │   ├── reminder_platform.dart  # OS notification operations behind an interface
│   │   ├── reminder_scheduler.dart # Scheduler seam, status and disabled fallback
│   │   ├── local_reminder_scheduler.dart # Re-arms pending reminders, permission flow, taps
│   │   ├── flutter_local_notifications_platform.dart # flutter_local_notifications adapter
│   │   └── constants.dart          # Locale helpers, app constants
│   ├── theme/               # Material 3 light/dark theme with dynamic accent
│   │   ├── app_theme.dart    # Builds light and dark ThemeData from the tokens and route transitions
│   │   ├── design_tokens.dart # Spacing, type, radius and elevation tokens
│   │   ├── motion.dart      # Motion tokens: three durations, two curves, reduce-motion helper
│   │   └── fade_through_page_transitions.dart # Page transition builders that honour reduce motion
│   └── widgets/             # Reusable UI widgets
│       ├── note_list.dart          # Dismissible note list with search highlighting
│       ├── dialogs.dart            # Delete confirmation, undo snackbar
│       ├── empty_state.dart        # Empty state widget
│       ├── onboarding_welcome.dart # First-run welcome dialog
│       ├── folders_dialog.dart     # Folder management dialog
│       ├── language_picker_dialog.dart # Language selector with search
│       ├── app_version_text.dart   # "Version x (y)" from package_info_plus, with fallback
│       ├── link_dialog.dart        # Add, edit, remove or visit a link
│       ├── local_image_embed.dart  # Quill embed builder for stored image files
│       ├── note_action_bar.dart    # Editor save FAB (archive and delete live on the note list)
│       ├── note_broken_view.dart   # Read-only fallback for unparseable note content
│       ├── note_color_picker_dialog.dart # Per-note highlight colour picker
│       ├── note_editor_app_bar.dart # Note editor app bar: phone overflow menu, full row on wide screens
│       ├── note_editor_form.dart   # Title field, single-row Quill toolbar with More menu, editor
│       ├── note_folder_picker_dialog.dart # Move-to-folder picker, with folder paths
│       ├── note_share_dialog.dart  # Format picker for sharing a note as a file
│       ├── note_picker_dialog.dart # Picker for appending a shared capture to a note
│       ├── reminder_dialog.dart    # Date/time pickers and clear reminder
│       ├── tags_dialog.dart        # Tag manager and the per-note tag editor
│       ├── changelog_dialog.dart   # Responsive What's new page or tablet dialog
│       ├── changelog_flow.dart     # Menu-only changelog opener
│       ├── data_transfer_section.dart # Storage usage, export and import on the settings screen
│       └── settings/               # Settings screen sections, one per task
│           ├── settings_common.dart # Titled card, switch row, radio row
│           ├── appearance_settings_section.dart # Accent colour picker
│           ├── view_settings_section.dart  # Tags, previews, rows, FAB
│           ├── sort_settings_section.dart  # Sort order
│           ├── language_settings_section.dart # Language override
│           ├── reminders_settings_section.dart # Notification and exact-alarm status
│           └── about_settings_section.dart # App identity and licences
├── test/                   # Unit and widget tests (81 test files)
│   ├── store_frame.dart            # Store listing screenshot frame widget
│   ├── test_helpers.dart           # MemoryRepo, MockRepository
│   └── fixtures/<version>/         # committed Hive boxes, copied to temp dirs by tests
├── tool/                   # Development tools
│   ├── build_changelog.dart # Generates changelog data from CHANGELOG.md and checks it
│   ├── release_notes.dart  # Generates store release notes and validates tags/copy
│   ├── ci_test.sh          # CI test script
│   └── store_screenshots_test.dart # Store screenshot generator (not run by flutter test)
├── flutter_test_config.dart # Font preloading, tolerant golden comparator
├── integration_test/       # Smoke tests
│   └── app_test.dart
├── assets/                 # Static assets
│   ├── fonts/              # Inter font family (4 weights)
│   └── images/             # Icons, launch screen branding, GitHub banner
├── android/                # Android platform files (Gradle, Fastlane, res)
├── ios/                    # iOS platform files (Xcode, Fastlane, Runner, Share Extension)
├── .fvmrc                  # Pinned Flutter SDK version
├── pubspec.yaml            # Project manifest
├── analysis_options.yaml   # very_good_analysis + dart_code_linter
├── l10n.yaml               # Localization config
└── README.md, CONTRIBUTING.md, ARCHITECTURE.md, CHANGELOG.md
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

**Name:** Fox List

**Description:** A simple, local-first notes app with rich text editing. Supports folders, search, dark mode and 31 locales. Zero cloud dependency.

**Technologies:** Flutter, Dart 3.6+, Provider, hive_ce, Flutter Quill,
`package_info_plus` (runtime version), `url_launcher` (opens the repository and
store links in the system browser), `app_links` (receives `fox://` links),
`flutter_local_notifications` (local note reminders), `flutter_timezone` and
`timezone` (local wall-clock scheduling), image_picker, path_provider, uuid.
Share-sheet capture uses a small method channel implemented in `MainActivity.kt`
and `ShareBridge.swift` plus an iOS Share Extension, with no new package
dependency.

**Platforms and distribution:** Android and iOS, through Google Play and the App
Store. Release builds are produced by CI and the platform toolchains.

### 3.2. Data Layer

**Name:** Hive Storage

**Description:** Four Hive boxes (`notes_db`, `folders_db`, `settings_db`,
`schema_db`) with handwritten TypeAdapters. There is no `build_runner` step and
no `*.g.dart` files. Note content is stored as Quill Delta JSON.

**Technologies:** Hive, Hive Flutter

**Storage boxes:**

- `notes_db`: Note objects (UUID key, Quill Delta content, pinned, tags, folderId,
  colour, timestamps, `deletedAt`, `archivedAt`, nullable `remindAt`)
- `folders_db`: Folder objects (UUID key, name, parentId, timestamps)
- `settings_db`: a single Settings object (locale, view preferences, sort,
  accent colour, note list density, standalone tags, tag filter visibility).
  The light/dark mode is session-only and never stored; field 0 is still
  written as `system` so older builds can read the record.
- `schema_db`: the on-disk schema version used to pick the migrations to run

**Startup resilience:** `StorageService.init` opens `notes_db` and `folders_db` before `settings_db`; a settings failure falls back to in-memory defaults. Each record is read individually, so one record stored under the wrong type is skipped and counted (`NotesController.unreadableNotes`) instead of aborting the load. A corrupt frame (CRC mismatch) is truncated by Hive when the box opens, so it never reaches that skip and the record is lost rather than counted. A failed init leaves the service uninitialised, and `FoxRoot` re-runs the whole startup from the failure screen's Retry button.

**Trash:** deleting a note sets its `deletedAt` instead of removing the record, so the note leaves every list but stays in `notes_db`. `NotesMutations` keeps those notes in a trash list, oldest purge first, and restores one to its folder and sort position by clearing `deletedAt`. A bounded in-memory undo stack (20 ids per session) restores deletes in order. On every `load()`, trashed notes older than `Note.trashRetention` (30 days) are deleted permanently, and the startup image sweep then removes any attachment they alone referenced. Restore, permanent delete and empty trash are the only paths that free a trashed note's images.

**Archive:** setting `archivedAt` takes a note out of the main list and search without deleting it. `ArchiveMutations` owns the archived list; restore clears `archivedAt` and returns the note to its folder and sort position. The include-archived setting puts them back in the main list and search. Archive and delete actions live on the note list; the editor only saves.

### 3.3. Rich Text Editor

**Name:** Flutter Quill integration

**Description:** A Quill Delta-based editor embedded in `NoteDetailPage`, with
bold, italic, bullet and ordered lists and a formatting toolbar. Links are added
through the app's own dialog (`widgets/link_dialog.dart`) rather than the
library's, because the library's visit button launches straight away. Every
launch goes through `services/note_links.dart`: web links open directly, any
other scheme is confirmed first, and a launch the device cannot handle reports
an error instead of failing silently.

**Technologies:** flutter_quill ^11.6.0, url_launcher ^6.3.2

### 3.4. State Management

**Name:** Provider (ChangeNotifier)

**Description:** Three ChangeNotifiers:

- `ThemeProvider`: effective light/dark mode and accent colour. It follows the
  system brightness at launch and live while open; a tap sets a session-only
  override that is not persisted
- `LocaleProvider`: language override, persisted in the `settings_db` Hive box
  through `SettingsService`
- `NotesController`: the note list's state. Composes the pure `NotesQuery`, the
  `NotesMutations` write layer, the `FolderMutations` folder writes and the
  `ViewPreferences` owner, and is the only one that notifies listeners

**Technologies:** provider ^6.1.5

### 3.5. Theme Engine


**Name:** AppTheme

**Description:** Material 3 light and dark themes with a dynamic accent colour.
A single `AppTheme` class exposes `light(Color)` and `dark(Color)`. The active
brightness follows the system setting, with a session-only toggle that flips
between light and dark until the app is reopened. Ten accent
colours are defined in `models/note_colors.dart`. Spacing, type sizes, corner
radii and elevation come from `lib/theme/design_tokens.dart` (`DesignTokens`),
which the theme, the empty state, the settings sections and the note list row
read instead of hardcoded numbers.

**Technologies:** Material 3, `ThemeData`, the bundled Inter font family. There
is no `google_fonts` dependency and no runtime font download.

### 3.6. Image Attachments

**Name:** ImageStore

**Description:** Note images picked through the system photo picker or camera
are copied once into the app documents directory under `attachments/`, and the
Delta stores the path relative to that directory (for example
`attachments/0f2a.jpg`). `image_store.dart` exports the `dart:io` implementation
on mobile and desktop and a stub on the web. The editor only renders paths inside
`attachments/`, so a hand-edited Delta cannot point at another app file.

`NotesMutations` keeps an incrementally maintained reference count per
attachment path. A file is deleted only when it is provably unreachable: its
note was permanently deleted or purged from the trash, it was never stored
(picked then undone before a save, or a failed save), or a startup sweep found
it referenced by no live or trashed note. Images removed from an editor are
kept while the editor's undo history can restore them. Trashed notes keep their
images for the 30-day retention window.

**Technologies:** image_picker ^1.2.0, path_provider ^2.1.6, path ^1.9.1

### 3.7. Responsive Layout

**Name:** Home layout breakpoint

**Description:** `defaultStartup` sets the orientation mask from the screen's
shortest side through `supportedOrientationsFor`: a phone keeps portrait and
both landscape sides, a tablet may also be upside down. `Info.plist` carries the
same mask, which iOS intersects with it.

`HomePage` shows a single pane below `AppConstants.twoPaneBreakWidth` (600 dp)
measured on the shortest side, so a landscape phone keeps the phone layout. From
that width it shows the note list on the left and the editor or a placeholder on
the right. At or below the app-bar action breakpoint (472 dp, or 520 dp when
the Repair notes action is present) the home bar pins Search (or Clear while
searching) and the theme toggle as icons beside one overflow menu holding the
remaining actions; above it the full row of action icons renders directly. A selected note lives in `_HomePageState`, so rotating or resizing
across the breakpoint keeps it, and `NoteDetailPage.onClosed` reports back
instead of popping a route that was never pushed.

**Technologies:** Flutter `MediaQuery`, `SystemChrome.setPreferredOrientations`

### 3.8. Export and Import

**Description:** `FoxExporter` writes a `fox-export-YYYYMMDD-HHMM.zip` containing `fox-backup.json`, a `markdown/<folder>/<title>.md` tree and a `README.txt`. The JSON envelope is versioned (`format: fox-backup`, `schemaVersion: 1`) and carries notes, folders and settings plus a manifest of counts, so a partial archive is detectable. Markdown files start with YAML front matter and open without Fox List installed.

With "Encrypt export" on, the same zip is sealed into `fox-export-YYYYMMDD-HHMM.foxenc`: one JSON container with PBKDF2-HMAC-SHA256 (per-file iteration count in the header) and AES-256-GCM. The passphrase is never stored. The zip and the key derivation run on a worker isolate, and the file is written to a temporary name and renamed, so a cancelled run leaves nothing behind. The at-rest encryption decision is recorded in `docs/adr/0001-at-rest-encryption.md`.

`FoxImporter` decodes the same envelope, writes a pre-import backup of the current library into `backups/`, then merges: an existing note id wins unless the imported note has a newer `updatedAt`; folders match by id first, then by name case-insensitively. It accepts a bare `fox-backup.json`, an export zip or a `.foxenc` container, asking for the passphrase of an encrypted file and refusing everything before the first write. A corrupt or newer envelope is rejected before any write. Plain Markdown and text import is not implemented.

**Technologies:** `archive` (zip), `cryptography` (PBKDF2 and AES-GCM), `share_plus` (OS share sheet), `path_provider` (exports and backups directory), `file_picker` (choosing a backup to import). The codec lives in `lib/services/export/` and has no Flutter plugin dependency, so it is unit tested directly.

### 3.9. Local reminders

**Description:** A note can carry one nullable `remindAt` local date and time.
The editor bell opens date and time pickers plus clear reminder; the note list
shows a bell badge with the reminder time. `ReminderScheduler` sits behind an
interface and composes the pure `ReminderPolicy` with
`flutter_local_notifications`, `flutter_timezone` and the `timezone` database.

`ReminderPolicy` schedules a rolling 14-day window, soonest first, within the
platform pending cap (64 on iOS; overflow stays stored and is armed by a later
sync as earlier reminders pass). Every sync cancels pending notifications and
re-arms from the live notes, so clearing a reminder or deleting a note cancels
it, and app open, resume, timezone change and DST are handled by re-arming with
the current timezone. Android uses exact alarms when the user grants
`SCHEDULE_EXACT_ALARM` and falls back to inexact alarms with a visible
explanation when not. `POST_NOTIFICATIONS` is requested only when the user
first sets a reminder; a denial leaves the reminder saved and is explained in
the editor and in the Settings reminders section, which links back to system
settings. Notification taps carry `fox://note/<id>` into the same deep-link
handler as `app_links`. Android declares boot and notification receivers and
`RECEIVE_BOOT_COMPLETED`; no network permission is added.

**Technologies:** flutter_local_notifications ^22.3.3, timezone ^0.11.2,
flutter_timezone ^5.1.1


## 4. Module Boundary Convention

- **`widgets/`**: reusable UI components. No business logic.
- **Pages** (`home_page.dart`, `note_detail_page.dart`, `settings_page.dart`,
  `trash_page.dart`): full-screen pages that compose widgets and may use
  providers and services.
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

**Key Boxes:** `notes_db`, `folders_db`, `settings_db`, `schema_db`

**Version:** `hive_ce` 2.x / `hive_ce_flutter` 2.x (the maintained fork of
Hive 2). Migrated from `hive` 2.2.3 / `hive_flutter` 1.1.0 with box names,
adapter `typeId`s and field indices unchanged, so boxes written by 2.1.1 open
as-is; `test/hive_ce_migration_test.dart` reads a committed 2.1.1 fixture to
prove it.

### 5.2 Schema versioning

`StorageService.init` registers the adapters, opens every box, then runs the
ordered migrations in `lib/services/schema_migrations.dart` before the app
reads data. `schema_db` stores the schema version; boxes written before
versioning existed are treated as version 1. A fresh install has no stored
version either, so it is detected by its empty data boxes and records the
current version instead of replaying the legacy migrations.

Current version is 10. v2 added folder `icon` and `color`; v3 added note
`deletedAt` for the trash; v4 added the settings note list `density`; v5 added
the settings `hapticsEnabled` flag; v6 added note `archivedAt` and the settings
`includeArchived` flag; v7 added the settings onboarding flags, and its step
marks `onboardingComplete` on a library that already holds notes, so an existing
user does not get the first-run welcome after the update; v8 added note
`remindAt` for local reminders; v9 added the settings `standaloneTags` list;
v10 added the settings `showTagFilter` flag. The field steps are no-ops because the adapters
read the older shapes with a default, and the version is recorded so a later
build knows the data predates the field. A committed v3 fixture proves a
version-3 library keeps every note, trashed note, folder and setting while
gaining the new fields as null.

Rules for a stored model:

1. Never reuse or renumber a field index that shipped in a release.
2. Never renumber a `typeId`.
3. Append new fields at the next free index and give the adapter a default.
4. Bump `currentSchemaVersion` and add a step to `schemaMigrations`.

Adapters read fields tolerantly (`lib/models/adapter_utils.dart`), so a missing
field or an unexpected type falls back to a default instead of throwing. When a
migration fails, startup shows a recovery screen with retry and a JSON backup
copy, not a blank error page.

Committed binary fixtures live in `test/fixtures/<version>/`; each shipped
schema version keeps one so `test/schema_migrations_test.dart` can prove it
still opens.

### 5.3. Attachments Directory

**Name:** `attachments/`, inside the app documents directory

**Type:** Plain files copied from the system picker

**Purpose:** Holds note images. The Delta references each file by its path
relative to the documents directory, never by an absolute path, because the iOS
container path changes between installs and updates. Files are not part of the
Hive boxes, so `NotesMutations` maintains the reference counts and
`NotesController` runs the startup sweep that keeps the directory in step with
the notes.

## 6. External Integrations / APIs

**OS link handling (`url_launcher`).** The only outbound hand-off is a link from
a note: `services/note_links.dart` asks the platform to open `http`/`https` (and,
after confirmation, any other scheme such as `tel:` or `mailto:`) in the app the
user has registered for it. The app itself makes no request and receives nothing
back beyond "opened" or "not opened".

**Incoming `fox://` links (`app_links`).** The app also receives links,
registered by the Android manifest intent filter and the iOS `CFBundleURLTypes`
entry: `fox://new`, `fox://note/<id>`, `fox://search` and `fox://pinned`. The
plugin replays the launch link on one stream (`services/deep_link_source.dart`),
and `HomePage` runs the single handler. `services/deep_links.dart` parses and
resolves a link without depending on Flutter widgets, so it is unit tested
directly. A link names local data only; nothing is fetched, and an unknown or
missing target opens nothing or reports that the note is not found.

**App-icon shortcuts.** Long-pressing the app icon offers New note, Search and
Pinned. Android declares them as static shortcuts in
`android/app/src/main/res/xml/shortcuts.xml`; each sends the matching `fox://`
VIEW intent through the same intent filter to `MainActivity`, so it reaches the
deep-link stream unchanged. iOS declares the same items in
`Info.plist` (`UIApplicationShortcutItems`); `AppDelegate` and `SceneDelegate`
forward the selected shortcut through the `com.teamsuperpanda.fox/shortcuts`
channel, queueing a cold-start item until Dart listens. Dart maps the shortcut
id to a `fox://` link (`foxShortcutLink`) before the shared parser, so a
shortcut and a deep link always take the same route.

**Home-screen widgets (`FoxWidgetProvider`, `FoxWidgetService`, `FoxWidget`).** The app writes one small JSON snapshot (note ids, truncated titles and previews, colours, the accent, localized labels) over the private `fox/home_widgets` method channel; there is no plugin dependency and no network access. Android keeps the snapshot in private app preferences (`android/app/src/main/kotlin/com/teamsuperpanda/fox/FoxWidgetStore.kt`) and refreshes the collection widget through `FoxWidgetService`; the widget only reads the snapshot and never opens Hive. iOS stores the snapshot in the `group.com.teamsuperpanda.fox` App Group defaults (`ios/Runner/FoxWidgetPlugin.swift`) and reloads WidgetKit timelines for the extension in `ios/FoxWidget/` (small quick add, medium recent notes and Lock Screen quick add). Widget taps open `fox://new` or `fox://note/<id>`, reusing the deep-link handler. When `redactWidgetTitles` is set (ready for an app lock), titles and previews are emptied before the snapshot leaves the app, and the widgets show only the hidden-titles label.

**Incoming share-sheet captures (Android `ACTION_SEND`, iOS Share Extension).**
Android declares `ACTION_SEND` and `ACTION_SEND_MULTIPLE` for `text/plain` and
reads the intent in `MainActivity`; iOS adds a Share Extension target that
writes the shared text and URLs to `Library/Caches/pending-share.json` in the
App Group `group.com.teamsuperpanda.fox` and opens `fox://share`. Both sides
hand payloads to Dart through the `fox/share` method channel, queued until the
app listens so a cold start and a warm start behave the same.
`services/share_capture.dart` parses the payload without Flutter widgets and
builds the prefilled title and body (one shared item per line, the first line
as the title), and `HomePage` opens the note editor without saving anything.
The editor offers "Add to existing note", which drops the draft and opens the
chosen note with the shared text appended, still unsaved until the user
confirms. Nothing in the flow touches the network.

**Local notifications (`flutter_local_notifications`).** `services/`
`local_reminder_scheduler.dart` schedules per-note reminders with the device's
own notification scheduler. The payload is a local `fox://note/<id>` path, so a
tap reuses the incoming-link handler and opens the note without any request.
The Android manifest adds the plugin's scheduled-notification and boot
receivers plus notification permissions, still with no network permission; iOS
uses the local notification APIs only. Timezone changes and DST re-arm from
Dart on the next sync (app open, resume or notification tap).

`image_picker` opens the platform photo picker and camera; the app copies the
chosen file locally and reads nothing back from the picker's temporary path.
`path_provider` supplies the documents directory. There are no network
requests, no analytics and no telemetry at runtime.

## 7. Deployment and Infrastructure

- **CI:** GitHub Actions, `.github/workflows/ci.yml` (format check, analyze, tests), `.github/workflows/release.yml` (tag validation, release gate, store upload via reusable `.github/workflows/play.yml` and `.github/workflows/apple.yml`, draft release publish; called by `.github/workflows/release_please.yml`, a `v*` tag or a manual dispatch), `.github/workflows/flutter_stable.yml` (weekly Flutter pin bump); Flutter version pinned in `.fvmrc`
- **Platforms:** Android, iOS
- **Code generation:** localization only (`flutter gen-l10n`). Hive adapters are
  handwritten.
- **iOS dependencies:** Swift Package Manager, enabled with
  `flutter config --enable-swift-package-manager` before `flutter pub get` in
  `.github/workflows/ci.yml` and `.github/workflows/apple.yml`. There is no
  `Podfile`; the first `flutter build ios` migrates `ios/Runner.xcodeproj` and
  resolves the packages.
- **Distribution:** Google Play, Apple App Store

## 8. Security Considerations

- **Data at rest:** Stored locally in Hive boxes via path_provider. No encryption; the
  decision and its cost are recorded in `docs/adr/0001-at-rest-encryption.md`.
- **Exports:** the default zip is plain, with Markdown and JSON intact. "Encrypt export"
  seals the same zip with AES-256-GCM under a PBKDF2-derived key from a passphrase that
  is never stored, and states in the UI that a lost passphrase means a lost backup.
- **Backups:** the iOS app excludes its Documents and Application Support
  directories from device backups (`NSURLIsExcludedFromBackupKey`), and Android
  sets `android:allowBackup="false"`.
- **Network:** No network requests, no telemetry, no analytics. The Android
  release manifest requests no `INTERNET` permission; the debug and profile
  manifests add it for the Flutter tool.
- **iOS privacy manifest:** `ios/Runner/PrivacyInfo.xcprivacy` declares the
  required-reason APIs in use (file timestamp, user defaults), no
  tracking and no collected data. Local notifications need no network or
  tracking declaration.
- **Share-sheet handoff:** Android passes the share intent through the activity
  and memory only. The iOS Share Extension writes a pending payload to the App
  Group container's `Library/Caches` (excluded from backups) and the app removes
  it as soon as it reads it. Neither path stores a note before the user saves.

## 9. Development and Testing

- **Testing:** `flutter_test` for unit and widget tests (81 test files), including reminder policy, scheduler fake-clock/fake-platform, migration fixture, editor dialog and settings widget tests. Store screenshots are generated by `tool/store_screenshots_test.dart`, a screenshot tool that is not part of the test gate. Integration smoke tests.
- **Linting:** `very_good_analysis` + `dart_code_linter`
- **Localization:** ARB-based (`l10n.yaml`, 31 ARB files, 31 supported locales)
- **CI Script:** `tool/ci_test.sh` runs `flutter test`

### Performance budgets

`test/benchmark_test.dart` builds a 5,000 note library in memory and fails when a budget is exceeded. It runs in the normal suite, so `tool/ci_test.sh` enforces it.

| Operation | Budget | Measured in this container |
|---|---|---|
| Load 5,000 notes and build the visible list | 2 s | ~160 ms |
| First search (cold text cache) | 1.5 s | ~190 ms |
| Warm search | 100 ms | ~17 ms |
| Re-sort 5,000 notes | 100 ms | ~14 ms |
| Pin one note | 50 ms | ~11 ms |

The measurements are a container baseline, not a mid-range device baseline, so the budgets are deliberately loose: CI fails on an order-of-magnitude regression, not on noise. Four structures keep these paths cheap: `lib/services/note_search.dart` folds each note into a cached search document on first use, so a keystroke scores against prepared text instead of re-parsing content; `NotesQuery` filters and searches in one pass and folds each title once per sort rather than twice per comparison; `NotesMutations` keeps an id to index map so a lookup, update or pin touches one list slot instead of copying the whole list; and `lib/widgets/note_list.dart` uses `ListView.builder`, so only visible rows build. Memory for 10,000 notes is not measured; the cached plain text is the dominant per-note cost and is bounded by note size.

## 10. Future Considerations

- Named routing as pages grow beyond the current two screens
- Search ranking and filters
- Wider dialog and form test coverage

## 11. Project Identification

**Project Name:** Fox List

**Version:** 3.0.0 (build 21)

**Repository URL:** https://github.com/teamsuperpanda/fox

**License:** MIT for the code; the Fox List name and brand assets are proprietary
and not covered by that license.

**Date of Last Update:** 2026-12-20

## 12. Glossary

**Hive:** fast key-value database for Flutter and Dart

**Provider:** state management library built on ChangeNotifier and InheritedWidget

**Flutter Quill:** rich text editor based on the Quill Delta format

**ChangeNotifier:** observable object that notifies listeners of state changes

**Delta:** JSON-based rich text format used by the Quill editor
