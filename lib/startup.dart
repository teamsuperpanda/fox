import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:fox/app.dart';
import 'package:fox/bootstrap.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/widgets/startup_failure_screen.dart';

export 'package:fox/bootstrap.dart' show StartupBundle;

typedef StartupTask = Future<StartupBundle> Function();

/// Orientations allowed on a screen of [size].
///
/// A phone keeps everything but upside down, where the notch and the status
/// bar sit on the wrong edge. A tablet may also flip over, matching the
/// `UISupportedInterfaceOrientations~ipad` entry in `Info.plist`.
List<DeviceOrientation> supportedOrientationsFor(Size size) {
  if (size.shortestSide >= AppConstants.twoPaneBreakWidth) {
    return DeviceOrientation.values;
  }
  return const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];
}

/// The real startup: set the orientation, open storage, then build the app.
///
/// [initStorage] is injectable so tests can run Hive against a temp directory
/// without the path_provider plugin.
Future<StartupBundle> defaultStartup({StorageInitializer? initStorage}) async {
  final view = WidgetsBinding.instance.platformDispatcher.implicitView;
  final size =
      view == null ? Size.zero : view.physicalSize / view.devicePixelRatio;
  await SystemChrome.setPreferredOrientations(supportedOrientationsFor(size));
  final bundle = await bootstrap(initStorage: initStorage);
  return bundle;
}

/// Runs [startup] and shows the failure screen with a working Retry.
///
/// Retrying re-runs the whole startup, so fixing the cause (freeing space,
/// closing another process, rotating a corrupt file away) makes the app open
/// without restarting the process.
class FoxRoot extends StatefulWidget {
  const FoxRoot({
    required this.startup,
    this.appBuilder,
    this.onStartupComplete,
    super.key,
  });

  final StartupTask startup;
  final Widget Function(StartupBundle bundle)? appBuilder;

  /// Called once startup succeeds or fails, to clear the native splash.
  /// Defaults to [FlutterNativeSplash.remove]; tests inject a spy.
  final VoidCallback? onStartupComplete;

  @override
  State<FoxRoot> createState() => _FoxRootState();
}

class _FoxRootState extends State<FoxRoot> with WidgetsBindingObserver {
  StartupBundle? _bundle;
  Object? _error;
  List<DeviceOrientation>? _orientations;

  @override
  void initState() {
    super.initState();
    _orientations = _currentOrientations();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static List<DeviceOrientation>? _currentOrientations() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return null;
    return supportedOrientationsFor(
      view.physicalSize / view.devicePixelRatio,
    );
  }

  /// The launch size says nothing about a window that resizes later, so an
  /// iPad opened in Slide Over would keep the phone mask all session.
  @override
  void didChangeMetrics() {
    final orientations = _currentOrientations();
    if (orientations == null || listEquals(orientations, _orientations)) {
      return;
    }
    _orientations = orientations;
    unawaited(SystemChrome.setPreferredOrientations(orientations));
  }

  Future<void> _start() async {
    // The previous error stays on screen until this attempt settles, so the
    // failure screen keeps its state and can show the retry spinner.
    try {
      final bundle = await widget.startup();
      if (!mounted) return;
      setState(() {
        _bundle = bundle;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
    (widget.onStartupComplete ?? FlutterNativeSplash.remove)();
  }

  @override
  Widget build(BuildContext context) {
    final bundle = _bundle;
    if (bundle != null) {
      return widget.appBuilder?.call(bundle) ?? _defaultApp(bundle);
    }

    return MaterialApp(
      title: 'Fox Notes',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: _error == null
          ? const Scaffold(body: SizedBox.shrink())
          : StartupFailureScreen(error: '$_error', onRetry: _start),
    );
  }

  Widget _defaultApp(StartupBundle bundle) {
    return FoxApp(
      notesController: bundle.notesController,
      themeProvider: bundle.themeProvider,
      localeProvider: bundle.localeProvider,
    );
  }
}
