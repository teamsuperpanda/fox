import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/home_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/notes_controller.dart';

/// Shows the home page and opens the first-run welcome once, when the stored
/// settings say the user has not finished it yet.
class WelcomeGate extends StatefulWidget {
  const WelcomeGate({
    required this.controller,
    this.incomingLinks = const Stream.empty(),
    super.key,
  });

  final NotesController controller;

  /// Forwarded to [HomePage] so first-run users still get deep links.
  final Stream<String> incomingLinks;

  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.controller.onboardingComplete) return;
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
      );
}

/// Three swipeable cards introducing the app, with Skip and an optional
/// sample note. Dismissing it records the flag so it never shows again.
class OnboardingWelcome extends StatefulWidget {
  const OnboardingWelcome({required this.controller, super.key});

  final NotesController controller;

  @override
  State<OnboardingWelcome> createState() => _OnboardingWelcomeState();
}

class _OnboardingWelcomeState extends State<OnboardingWelcome> {
  static const int _cardCount = 3;

  final _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  (IconData, String, String) _card(AppLocalizations l10n, int index) =>
      switch (index) {
        0 => (Icons.notes, l10n.onboardingTitle1, l10n.onboardingBody1),
        1 => (
            Icons.phonelink_lock,
            l10n.onboardingTitle2,
            l10n.onboardingBody2,
          ),
        _ => (
            Icons.folder_outlined,
            l10n.onboardingTitle3,
            l10n.onboardingBody3,
          ),
      };

  Future<void> _finish() async {
    await widget.controller.completeOnboarding();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addSampleNote() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final note = await widget.controller.mutations.addOrUpdate(
      title: l10n.sampleNoteTitle,
      content: const NoteContentCodec().fromPlainText(l10n.sampleNoteBody),
    );
    await widget.controller.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(l10n.sampleNoteAdded),
        action: SnackBarAction(
          label: l10n.removeSampleNote,
          onPressed: () =>
              unawaited(widget.controller.mutations.remove(note.id)),
        ),
      ),
    );
  }

  void _next() {
    if (_page == _cardCount - 1) {
      unawaited(_finish());
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _WelcomeFrame(
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: _finish,
            child: Text(l10n.onboardingSkip),
          ),
        ),
        _WelcomePages(
          controller: _pageController,
          count: _cardCount,
          onChanged: (page) => setState(() => _page = page),
          cardBuilder: (index) => _WelcomeCard(card: _card(l10n, index)),
        ),
        _WelcomeControls(
          page: _page,
          count: _cardCount,
          isLast: _page == _cardCount - 1,
          l10n: l10n,
          onNext: _next,
          onSample: _addSampleNote,
        ),
      ],
    );
  }
}

class _WelcomeFrame extends StatelessWidget {
  const _WelcomeFrame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
}

class _WelcomeControls extends StatelessWidget {
  const _WelcomeControls({
    required this.page,
    required this.count,
    required this.isLast,
    required this.l10n,
    required this.onNext,
    required this.onSample,
  });

  final int page;
  final int count;
  final bool isLast;
  final AppLocalizations l10n;
  final VoidCallback onNext;
  final VoidCallback onSample;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageDots(page: page, count: count),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onNext,
          child: Text(isLast ? l10n.onboardingStart : l10n.onboardingNext),
        ),
        if (isLast)
          TextButton(
            onPressed: onSample,
            child: Text(l10n.onboardingSample),
          ),
      ],
    );
  }
}

class _WelcomePages extends StatelessWidget {
  const _WelcomePages({
    required this.controller,
    required this.count,
    required this.onChanged,
    required this.cardBuilder,
  });

  final PageController controller;
  final int count;
  final ValueChanged<int> onChanged;
  final Widget Function(int index) cardBuilder;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 240,
        child: PageView.builder(
          controller: controller,
          itemCount: count,
          onPageChanged: onChanged,
          itemBuilder: (context, index) => cardBuilder(index),
        ),
      );
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.card});

  final (IconData, String, String) card;

  @override
  Widget build(BuildContext context) {
    final (icon, title, body) = card;
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 56, color: colorScheme.primary),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.page, required this.count});

  final int page;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var index = 0; index < count; index++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: index == page ? 20 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: index == page
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}
