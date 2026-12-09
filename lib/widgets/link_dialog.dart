import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

/// What the user chose in [LinkDialog].
enum LinkEditAction { save, remove, visit }

/// The outcome of [LinkDialog]: the chosen [action] and the link it applied to.
class LinkDialogResult {
  const LinkDialogResult(this.action, this.link);
  final LinkEditAction action;
  final String link;
}

/// Adds, edits, removes or visits the link on the current selection.
///
/// This replaces flutter_quill's own link dialog, whose visit button calls
/// `launchUrl` directly and so skips the confirmation `openNoteLink` applies
/// to non-web schemes.
class LinkDialog extends StatefulWidget {
  const LinkDialog({this.initialLink, super.key});

  /// The link already on the selection, or null when adding a new one.
  final String? initialLink;

  @override
  State<LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<LinkDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _linkCtrl = TextEditingController(text: widget.initialLink ?? '');

  String get _link => _linkCtrl.text.trim();

  bool get _hasLink => (widget.initialLink ?? '').isNotEmpty;

  @override
  void dispose() {
    _linkCtrl.dispose();
    super.dispose();
  }

  void _submit(LinkEditAction action) {
    if (action == LinkEditAction.remove) {
      Navigator.of(context).pop(LinkDialogResult(action, ''));
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final link = _normaliseLink(_link);
    if (link != null) {
      Navigator.of(context).pop(LinkDialogResult(action, link));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(_hasLink ? l10n.linkEditLabel : l10n.linkAddLabel),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _linkCtrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) =>
              _normaliseLink(value) == null ? l10n.invalidUrl : null,
          onFieldSubmitted: (_) => _submit(LinkEditAction.save),
        ),
      ),
      actions: [
        if (_hasLink) ...[
          TextButton(
            onPressed: () => _submit(LinkEditAction.visit),
            child: Text(l10n.openLinkAction),
          ),
          TextButton(
            onPressed: () => _submit(LinkEditAction.remove),
            child: Text(l10n.removeLink),
          ),
        ],
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => _submit(LinkEditAction.save),
          child: Text(l10n.linkApply),
        ),
      ],
    );
  }
}

/// The link to store and launch for [raw], or null when it is not one.
///
/// A scheme-less host such as `example.com` gains `https://`, matching what a
/// tap on the same text in the body accepts. `openNoteLink` then validates the
/// scheme and confirms the non-web ones.
String? _normaliseLink(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  if (uri.scheme.isNotEmpty) return trimmed;
  // A relative path (`/notes`) or anything with whitespace is not a host.
  if (trimmed.startsWith('/') || trimmed.contains(RegExp(r'\s'))) return null;
  final withScheme = Uri.tryParse('https://$trimmed');
  final host = withScheme?.host ?? '';
  if (host.isEmpty) return null;
  if (!host.contains('.') && host != 'localhost') return null;
  return 'https://$trimmed';
}
