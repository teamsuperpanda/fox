import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/feedback_service.dart';

/// Read-only fallback for a note whose stored content will not parse.
///
/// The raw payload is shown and can be copied so nothing is lost, and the note
/// is never written over.
class NoteBrokenView extends StatelessWidget {
  const NoteBrokenView({
    required this.rawContent,
    required this.onBack,
    super.key,
  });

  final String rawContent;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.back,
          onPressed: onBack,
        ),
        title: Text(l10n.brokenNoteTitle),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.brokenNoteMessage),
              const SizedBox(height: 12),
              _CopyRawButton(text: rawContent, label: l10n.copyRawContent),
              const SizedBox(height: 16),
              Expanded(child: _RawContent(rawContent)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CopyRawButton extends StatelessWidget {
  const _CopyRawButton({required this.text, required this.label});

  final String text;
  final String label;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: text));
        if (!context.mounted) return;
        const FeedbackService().message(
          context,
          AppLocalizations.of(context).rawContentCopied,
        );
      },
      icon: const Icon(Icons.copy),
      label: Text(label),
    );
  }
}

class _RawContent extends StatelessWidget {
  const _RawContent(this.rawContent);

  final String rawContent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: SelectableText(
          rawContent,
          style: const TextStyle(fontFamily: 'monospace'),
        ),
      ),
    );
  }
}
