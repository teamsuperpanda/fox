import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/home_page.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/share_capture.dart';
import 'package:fox/widgets/onboarding_welcome.dart';

/// Shows the home page and opens the first-run welcome once, when the stored
/// settings say the user has not finished it yet and the library is empty.
class WelcomeGate extends StatefulWidget {
  const WelcomeGate({
    required this.controller,
    this.incomingLinks = const Stream.empty(),
    this.incomingShares = const Stream.empty(),
    this.notificationLinks = const Stream.empty(),
    super.key,
  });

  final NotesController controller;

  /// Forwarded to [HomePage] so first-run users still get deep links.
  final Stream<String> incomingLinks;

  /// Forwarded to [HomePage] so first-run users still get share captures.
  final Stream<SharePayload> incomingShares;

  /// Reminder notification taps, forwarded to [HomePage].
  final Stream<String> notificationLinks;

  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Notes already on disk mean an existing library (a restore imported on
      // a fresh install), so neither the welcome nor its sample note applies.
      if (widget.controller.onboardingComplete || widget.controller.hasNotes) {
        return;
      }
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => OnboardingWelcome(controller: widget.controller),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => HomePage(
        controller: widget.controller,
        incomingLinks: widget.incomingLinks,
        incomingShares: widget.incomingShares,
        notificationLinks: widget.notificationLinks,
      );
}
