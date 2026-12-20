import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/widget_snapshot.dart';

/// Platform bridge that receives a widget snapshot.
///
/// Android writes it to private SharedPreferences and refreshes every placed
/// AppWidget; iOS writes it to the App Group defaults and reloads timelines.
abstract class WidgetHost {
  Future<void> updateSnapshot(String snapshotJson);
}

/// Method-channel implementation used on Android and iOS.
///
/// The channel is deliberately private to this app: no plugin dependency, no
/// network access, and a no-op when the host is absent (tests and desktop).
class MethodChannelWidgetHost implements WidgetHost {
  const MethodChannelWidgetHost({
    MethodChannel channel = const MethodChannel('fox/home_widgets'),
  }) : _channel = channel;

  final MethodChannel _channel;

  @override
  Future<void> updateSnapshot(String snapshotJson) async {
    try {
      await _channel.invokeMethod<void>('sync', snapshotJson);
    } on MissingPluginException {
      // No native host (widget tests, unsupported platform): nothing to do.
    } on PlatformException catch (e) {
      debugPrint('Fox widgets: snapshot sync failed: ${e.message}');
    }
  }
}

/// Keeps the home-screen widgets in step with the notes library.
///
/// Listens to the notes controller and the extra listenables (theme and
/// locale), debounces bursts of edits, builds the snapshot and hands it to the
/// host. Every failure is logged instead of escaping: a widget failing to
/// refresh must never break editing.
class WidgetSyncService {
  WidgetSyncService({
    required NotesController controller,
    required WidgetHost host,
    required AppLocalizations Function() localizations,
    required String Function() accentColor,
    bool Function()? redactTitles,
    Listenable? extraListenables,
    Duration debounce = const Duration(milliseconds: 250),
  })  : _controller = controller,
        _host = host,
        _localizations = localizations,
        _accentColor = accentColor,
        _redactTitles = redactTitles ?? _neverRedact,
        _debounce = debounce,
        _sources = Listenable.merge([
          controller,
          if (extraListenables != null) extraListenables,
        ]);

  final NotesController _controller;
  final WidgetHost _host;
  final AppLocalizations Function() _localizations;
  final String Function() _accentColor;
  final bool Function() _redactTitles;
  final Duration _debounce;
  final Listenable _sources;
  Timer? _timer;
  bool _started = false;
  bool _disposed = false;
  bool _syncing = false;
  bool _pending = false;

  static bool _neverRedact() => false;

  /// Starts listening for changes and writes the first snapshot.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _sources.addListener(_onChanged);
    await syncNow();
  }

  void _onChanged() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(_debounce, () => unawaited(syncNow()));
  }

  /// Builds and sends a snapshot immediately, cancelling any pending debounce.
  Future<void> syncNow() async {
    _timer?.cancel();
    _timer = null;
    if (_disposed) return;
    if (_syncing) {
      _pending = true;
      return;
    }
    _syncing = true;
    _pending = false;
    try {
      final snapshot = buildWidgetSnapshot(
        notes: _controller.allNotes,
        l10n: _localizations(),
        accentColor: _accentColor(),
        redactTitles: _redactTitles(),
      );
      await _host.updateSnapshot(snapshot.encode());
    } catch (e) {
      debugPrint('Fox widgets: failed to sync snapshot: $e');
    } finally {
      _syncing = false;
      if (_pending && !_disposed) {
        _pending = false;
        unawaited(syncNow());
      }
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    if (_started) _sources.removeListener(_onChanged);
  }
}
