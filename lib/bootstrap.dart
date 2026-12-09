import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/services/notes_controller.dart';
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

NoteAndFolderRepository _defaultRepository() => HiveNoteRepository.create();

SettingsService _defaultSettingsService() => SettingsService();

/// Opens storage and builds the runtime objects the app needs.
///
/// Every heavy dependency is a factory so tests can run the sequence against an
/// in-memory repository and a bare settings service. A failure propagates to
/// the caller, which owns retrying the whole sequence.
Future<StartupBundle> bootstrap({
  StorageInitializer? initStorage,
  RepositoryFactory createRepository = _defaultRepository,
  SettingsServiceFactory createSettingsService = _defaultSettingsService,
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
  final notesController = NotesController(
    createRepository(),
    settingsRepository: settingsService,
    imageStore: imageStore,
  );
  await notesController.load();

  final themeProvider = ThemeProvider(settingsRepository: settingsService);
  await themeProvider.load();

  final localeProvider = LocaleProvider(settingsRepository: settingsService);
  await localeProvider.load();

  return StartupBundle(
    notesController: notesController,
    settingsService: settingsService,
    themeProvider: themeProvider,
    localeProvider: localeProvider,
  );
}
