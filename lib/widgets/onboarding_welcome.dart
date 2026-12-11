import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';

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
  bool _closing = false;
  bool _savingSample = false;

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

  /// Persists the flag, then closes. A failed write still closes, because a
  /// dialog the user cannot dismiss is worse than a repeated welcome.
  Future<void> _finish() async {
    if (_closing) return;
    _closing = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final saved = await _saveOnboardingFlag();
    if (!mounted) return;
    Navigator.of(context).pop();
    if (!saved) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
    }
  }

  /// Never rethrows: a failed settings write is logged and reported, and the
  /// caller still closes the dialog.
  Future<bool> _saveOnboardingFlag() async {
    try {
      await widget.controller.completeOnboarding();
      return true;
    } catch (e) {
      debugPrint('OnboardingWelcome: failed to save the onboarding flag: $e');
      return false;
    }
  }

  /// Owns the close like [_finish]: a tap on Skip or the back gesture while the
  /// sample write is in flight returns early, so exactly one path pops.
  Future<void> _addSampleNote() async {
    if (_closing || _savingSample) return;
    setState(() {
      _closing = true;
      _savingSample = true;
    });
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final noteId = await _writeSampleNote(l10n);
    if (!mounted) return;
    // The flag is persisted before the dialog closes, so a failed write cannot
    // re-open the welcome on top of the sample it just added.
    final saved = await _saveOnboardingFlag();
    if (!mounted) return;
    Navigator.of(context).pop();
    if (noteId == null || !saved) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
      return;
    }
    messenger?.showSnackBar(_sampleNoteSnackBar(l10n, noteId));
  }

  Future<String?> _writeSampleNote(AppLocalizations l10n) async {
    // Start the sample in the filtered folder so the list the user is looking
    // at actually shows it.
    final selected = widget.controller.selectedFolderId;
    try {
      final note = await widget.controller.mutations.addOrUpdate(
        title: l10n.sampleNoteTitle,
        content: const NoteContentCodec().fromPlainText(l10n.sampleNoteBody),
        folderId: selected == AppConstants.unfiledFolderId ? null : selected,
      );
      return note.id;
    } catch (e) {
      debugPrint('OnboardingWelcome: failed to add the sample note: $e');
      return null;
    }
  }

  SnackBar _sampleNoteSnackBar(AppLocalizations l10n, String noteId) =>
      SnackBar(
        content: Text(l10n.sampleNoteAdded),
        action: SnackBarAction(
          label: l10n.removeSampleNote,
          onPressed: () => unawaited(_removeSampleNote(noteId)),
        ),
      );

  /// Never rethrows: a failed delete is logged, so the snackbar action cannot
  /// surface as an uncaught async error.
  Future<void> _removeSampleNote(String noteId) async {
    try {
      await widget.controller.mutations.remove(noteId);
    } catch (e) {
      debugPrint('OnboardingWelcome: failed to remove the sample note: $e');
    }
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

  void _onBack(bool didPop) {
    if (didPop) return;
    unawaited(_finish());
  }

  List<Widget> _content(AppLocalizations l10n) => [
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
          busy: _savingSample,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      // Without this the system back gesture dismisses the welcome without
      // recording the flag, so it returns on the next launch.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _onBack(didPop),
      child: _WelcomeFrame(children: _content(l10n)),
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
          child: SingleChildScrollView(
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
    required this.busy,
  });

  final int page;
  final int count;
  final bool isLast;
  final AppLocalizations l10n;
  final VoidCallback onNext;
  final VoidCallback onSample;

  /// True while a sample write is in flight; both close paths are disabled so
  /// the welcome cannot pop under a write that then pops a second time.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageDots(page: page, count: count),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : onNext,
          child: Text(isLast ? l10n.onboardingStart : l10n.onboardingNext),
        ),
        if (isLast)
          TextButton(
            onPressed: busy ? null : onSample,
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

  /// Card height at the default text scale; the box grows with the scale and
  /// the frame above it scrolls when the viewport is shorter than the dialog.
  static const double _cardHeight = 240;

  final PageController controller;
  final int count;
  final ValueChanged<int> onChanged;
  final Widget Function(int index) cardBuilder;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.textScalerOf(context).scale(_cardHeight),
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
