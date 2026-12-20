import 'package:flutter/material.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/deep_link_source.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/share_capture.dart';
import 'package:fox/services/share_source.dart';
import 'package:fox/theme/app_theme.dart';
import 'package:fox/welcome_gate.dart';
import 'package:provider/provider.dart';

/// The running app once startup has succeeded.
class FoxApp extends StatelessWidget {
  const FoxApp({
    required this.notesController,
    required this.themeProvider,
    required this.localeProvider,
    super.key,
  });

  final NotesController notesController;
  final ThemeProvider themeProvider;
  final LocaleProvider localeProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: localeProvider),
        ChangeNotifierProvider.value(value: notesController),
      ],
      child: MyApp(notesController: notesController),
    );
  }
}

class MyApp extends StatefulWidget {
  const MyApp({required this.notesController, super.key});

  final NotesController notesController;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  /// Created once: each build used to open a new OS link stream that nothing
  /// ever cancelled, while the page subscribes to a single one.
  late final Stream<String> _incomingLinks = foxIncomingLinks();
  late final Stream<SharePayload> _incomingShares = foxIncomingShares();

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();

    return MaterialApp(
      title: 'Fox Notes',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...quillLocalizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: resolveAppLocale,
      locale: localeProvider.locale,
      themeMode: themeProvider.themeMode,
      theme: AppTheme.light(themeProvider.accentColor),
      darkTheme: AppTheme.dark(themeProvider.accentColor),
      builder: AppTheme.applyReducedMotion,
      home: WelcomeGate(
        controller: widget.notesController,
        incomingLinks: _incomingLinks,
        incomingShares: _incomingShares,
        notificationLinks: widget.notesController.reminders.links,
      ),
    );
  }
}
