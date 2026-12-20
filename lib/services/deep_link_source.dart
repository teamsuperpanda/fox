import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fox/services/deep_links.dart';

/// Channel the iOS host uses to forward app-icon shortcut items, which arrive
/// as `UIApplicationShortcutItem` instead of a URL.
const foxShortcutsChannelName = 'com.teamsuperpanda.fox/shortcuts';

/// Links the OS hands the app: Android intents, iOS Shortcuts and any other
/// app opening a `fox://` URL.
///
/// The platform plugins replay the launch link on this stream, so a cold start
/// needs no separate initial-link call and cannot open a note twice.
Stream<String> foxIncomingLinks() {
  final deepLinks = AppLinks().uriLinkStream.map((uri) => uri.toString());
  if (defaultTargetPlatform != TargetPlatform.iOS) return deepLinks;
  return mergeFoxLinks(deepLinks, foxShortcutLinks());
}

/// `fox://` links for the iOS app-icon shortcuts.
///
/// A shortcut goes through the same stream and parser as a deep link, so the
/// two cannot take different routes. Cold-start items are queued by the host
/// and fetched when Dart starts listening; later items arrive on the `shortcut`
/// call.
Stream<String> foxShortcutLinks({
  MethodChannel channel = const MethodChannel(foxShortcutsChannelName),
}) {
  final source = _ShortcutLinkSource(channel);
  late final StreamController<String> controller;
  controller = StreamController<String>(
    onListen: () => source.listen(controller),
    onCancel: source.stop,
  );
  return controller.stream;
}

class _ShortcutLinkSource {
  _ShortcutLinkSource(this._channel);

  final MethodChannel _channel;
  final _buffered = <String>[];
  StreamController<String>? _controller;
  var _ready = false;

  void listen(StreamController<String> controller) {
    _controller = controller;
    _channel.setMethodCallHandler(_onCall);
    unawaited(_loadPending());
  }

  void stop() {
    _channel.setMethodCallHandler(null);
    _controller = null;
  }

  Future<dynamic> _onCall(MethodCall call) async {
    if (call.method == 'shortcut' && call.arguments is String) {
      _emit(call.arguments as String);
    }
    return null;
  }

  Future<void> _loadPending() async {
    try {
      final pending =
          await _channel.invokeListMethod<String>('getPendingShortcuts');
      for (final id in pending ?? const <String>[]) {
        final link = foxShortcutLink(id);
        if (link != null && !_buffered.contains(link)) _buffered.add(link);
      }
    } on MissingPluginException {
      // No host handler on another platform or in a test.
    } catch (e) {
      debugPrint('Fox: could not read pending shortcuts: $e');
    }
    _ready = true;
    final controller = _controller;
    if (controller != null && controller.hasListener) {
      _buffered.forEach(controller.add);
    }
    _buffered.clear();
  }

  void _emit(String shortcutId) {
    final link = foxShortcutLink(shortcutId);
    if (link == null) return;
    final controller = _controller;
    if (!_ready) {
      _buffered.add(link);
    } else if (controller != null && controller.hasListener) {
      controller.add(link);
    }
  }
}

/// Merges deep links and app-icon shortcuts in arrival order.
Stream<String> mergeFoxLinks(Stream<String> links, Stream<String> shortcuts) {
  final controller = StreamController<String>();
  StreamSubscription<String>? linkSub;
  StreamSubscription<String>? shortcutSub;
  controller
    ..onListen = () {
      linkSub = links.listen(controller.add, onError: controller.addError);
      shortcutSub =
          shortcuts.listen(controller.add, onError: controller.addError);
    }
    ..onCancel = () async {
      await linkSub?.cancel();
      await shortcutSub?.cancel();
    };
  return controller.stream;
}
