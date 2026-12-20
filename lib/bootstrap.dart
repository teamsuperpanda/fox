import 'dart:ui' show PlatformDispatcher;

import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/flutter_local_notifications_platform.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/local_reminder_scheduler.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/reminder_policy.dart';
import 'package:fox/services/reminder_scheduler.dart';
import 'package:fox/services/repository_hive.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/services/storage_service.dart';

/// Everything a successful startup produces.
class StartupBundle {
  const StartupBundle({
    required this.notesController,
    required this.settingsService,
    required this.themeProvider,
    required this.localeProvider,
  });

  final NotesController notesController;
  final SettingsService settingsService;
  final ThemeProvider themeProvider;
  final LocaleProvider localeProvider;
}

typedef StorageInitializer = Future<void> Function();
typedef RepositoryFactory = NoteAndFolderRepository Function();
typedef SettingsServiceFactory = SettingsService Function();
typedef ReminderSchedulerFactory = ReminderScheduler Function(
  LocaleProvider localeProvider,
);

NoteAndFolderRepository _defaultRepository() => HiveNoteRepository.create();

SettingsService _defaultSettingsService() => SettingsService();

ReminderScheduler _defaultReminderScheduler(LocaleProvider localeProvider) {
  return LocalReminderScheduler(
    platform: FlutterLocalNotificationsPlatform(),
    message: (note) => _reminderMessage(note, localeProvider),
  );
}

ReminderMessage _reminderMessage(Note note, LocaleProvider localeProvider) {
  final requested = localeProvider.locale ?? PlatformDispatcher.instance.locale;
  final locale = resolveAppLocale(requested, AppLocalizations.supportedLocales);
  final l10n = lookupAppLocalizations(locale);
  final title = note.title.trim();
  return ReminderMessage(
    title: l10n.reminder,
    body: title.isEmpty ? l10n.untitled : title,
    channelName: l10n.reminders,
  );
}

/// Opens storage and builds the runtime objects the app needs.
///
/// Every heavy dependency is a factory so tests can run the sequence against an
/// in-memory repository and a bare settings service. A failure propagates to
/// the caller, which owns retrying the whole sequence.
Future<StartupBundle> bootstrap({
  StorageInitializer? initStorage,
  RepositoryFactory createRepository = _defaultRepository,
  SettingsServiceFactory createSettingsService = _defaultSettingsService,
  ReminderSchedulerFactory createReminderScheduler = _defaultReminderScheduler,
}) async {
  await StorageService.init(initFlutter: initStorage);

  final settingsService = createSettingsService();
  final imageStore = ImageStore();
  try {
    await imageStore.init();
  } catch (_) {
    // No documents directory: the editor hides the attach button, the library
    // still opens.
  }
  final themeProvider = ThemeProvider(settingsRepository: settingsService);
  await themeProvider.load();

  final localeProvider = LocaleProvider(settingsRepository: settingsService);
  await localeProvider.load();

  final reminderScheduler = createReminderScheduler(localeProvider);
  await reminderScheduler.initialize();

  final notesController = NotesController(
    createRepository(),
    settingsRepository: settingsService,
    imageStore: imageStore,
    reminders: reminderScheduler,
  );
  await notesController.load();

  return StartupBundle(
    notesController: notesController,
    settingsService: settingsService,
    themeProvider: themeProvider,
    localeProvider: localeProvider,
  );
}
