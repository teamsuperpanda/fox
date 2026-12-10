import 'dart:async';

import 'package:flutter/services.dart';

/// A light haptic tap for a confirmed action. [enabled] carries the user's
/// haptics setting, so one gate covers every call site.
void lightHaptic({required bool enabled}) {
  if (!enabled) return;
  unawaited(HapticFeedback.selectionClick());
}
