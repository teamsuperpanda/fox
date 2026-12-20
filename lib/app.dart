import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/deep_link_source.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/share_capture.dart';
import 'package:fox/services/share_source.dart';
import 'package:fox/services/widget_sync.dart';
import 'package:fox/theme/app_theme.dart';
import 'package:fox/welcome_gate.dart';
import 'package:provider/provider.dart';

/// The running app once startup has succeeded.
class FoxApp extends StatelessWidget {
  const FoxApp({
    required this.notesController,
    required this.themeProvider,
    required this.localeProvider,
    this.widgetHost,
    this.redactWidgetTitles = false,
    super.key,
  });

  final NotesController notesController;
  final ThemeProvider themeProvider;
  final LocaleProvider localeProvider;

  /// Receives the home-screen widget snapshot. Defaults to the platform
  /// method channel; tests inject a fake.
  final WidgetHost? widgetHost;

  /// Hides titles and previews on home-screen widgets. Wired to the app lock
  /// when that feature lands; no lock exists in this build yet.
  final bool redactWidgetTitles;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: localeProvider),
        ChangeNotifierProvider.value(value: notesController),
      ],
      child: MyApp(
        notesController: notesController,
        widgetHost: widgetHost,
        redactWidgetTitles: redactWidgetTitles,
      ),
    );
  }
}

class MyApp extends StatefulWidget {
  const MyApp({
    required this.notesController,
    this.widgetHost,
    this.redactWidgetTitles = false,
    super.key,
  });

  final NotesController notesController;
  final WidgetHost? widgetHost;
  final bool redactWidgetTitles;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  /// Created once: each build used to open a new OS link stream that nothing
  /// ever cancelled, while the page subscribes to a single one.
  late final Stream<String> _incomingLinks = foxIncomingLinks();
  late final Stream<SharePayload> _incomingShares = foxIncomingShares();

  late final WidgetSyncService _widgetSync;

  @override
  void initState() {
    super.initState();
    final themeProvider = context.read<ThemeProvider>();
    final localeProvider = context.read<LocaleProvider>();
    _widgetSync = WidgetSyncService(
      controller: widget.notesController,
      host: widget.widgetHost ?? const MethodChannelWidgetHost(),
      localizations: () {
        final requested = localeProvider.locale ??
            WidgetsBinding.instance.platformDispatcher.locale;
        final resolved =
            resolveAppLocale(requested, AppLocalizations.supportedLocales);
        return lookupAppLocalizations(resolved);
      },
      accentColor: () => colorToHex(themeProvider.accentColor),
      redactTitles: () => widget.redactWidgetTitles,
      extraListenables: Listenable.merge([themeProvider, localeProvider]),
    );
    unawaited(_widgetSync.start());
  }

  @override
  void dispose() {
    _widgetSync.dispose();
    super.dispose();
  }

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
