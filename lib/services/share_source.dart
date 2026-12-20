import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fox/services/share_capture.dart';

/// The method channel the Android activity and iOS app delegate answer on.
const shareCaptureChannelName = 'fox/share';

/// Shares the OS hands the app through the share sheet.
///
/// Native keeps a payload that arrives before Dart is listening, so a cold
/// start is not lost: `listen` marks the stream ready and returns anything
/// queued, and later shares arrive on the same channel as `share` calls.
/// Unsupported platforms and unit tests have no handler, which is reported as
/// an empty stream rather than an error.
Stream<SharePayload> foxIncomingShares({MethodChannel? channel}) {
  final methodChannel = channel ?? const MethodChannel(shareCaptureChannelName);
  late final StreamController<SharePayload> controller;
  controller = StreamController<SharePayload>.broadcast(
    onListen: () {
      methodChannel.setMethodCallHandler((call) async {
        if (call.method != 'share') return null;
        final payload = SharePayload.fromPlatform(call.arguments);
        if (payload != null) controller.add(payload);
        return null;
      });
      unawaited(_listen(methodChannel, controller));
    },
    onCancel: () {
      methodChannel.setMethodCallHandler(null);
      unawaited(_stop(methodChannel));
    },
  );
  return controller.stream;
}

Future<void> _listen(
  MethodChannel channel,
  StreamController<SharePayload> controller,
) async {
  try {
    final queued = await channel.invokeListMethod<Object?>('listen');
    if (queued == null) return;
    for (final raw in queued) {
      final payload = SharePayload.fromPlatform(raw);
      if (payload != null) controller.add(payload);
    }
  } on MissingPluginException {
    // No share capture on this platform or in widget tests.
  } on PlatformException catch (e) {
    debugPrint('Fox: could not read pending shares: ${e.message}');
  }
}

Future<void> _stop(MethodChannel channel) async {
  try {
    await channel.invokeMethod<void>('stop');
  } on MissingPluginException {
    // Nothing to stop.
  } on PlatformException catch (e) {
    debugPrint('Fox: could not stop share capture: ${e.message}');
  }
}
