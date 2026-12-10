import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

/// Asks for an export passphrase, twice when a new one is being set.
///
/// Returns null when the user backs out, so no file is written.
Future<String?> showExportPassphraseDialog(
  BuildContext context, {
  required bool confirm,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => ExportPassphraseDialog(confirm: confirm),
  );
}

class ExportPassphraseDialog extends StatefulWidget {
  const ExportPassphraseDialog({required this.confirm, super.key});

  /// True when a passphrase is being chosen, so it is typed twice.
  final bool confirm;

  static const int minimumLength = 8;

  @override
  State<ExportPassphraseDialog> createState() => _ExportPassphraseDialogState();
}

class _ExportPassphraseDialogState extends State<ExportPassphraseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passphrase = TextEditingController();
  final _repeat = TextEditingController();

  @override
  void dispose() {
    _passphrase.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_passphrase.text);
  }

  String? _validatePassphrase(String? value) {
    final l10n = AppLocalizations.of(context);
    final text = value ?? '';
    if (text.isEmpty) return l10n.passphraseRequired;
    if (widget.confirm && text.length < ExportPassphraseDialog.minimumLength) {
      return l10n.passphraseTooShort;
    }
    return null;
  }

  String? _validateRepeat(String? value) {
    if (value != _passphrase.text) {
      return AppLocalizations.of(context).passphraseMismatch;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.confirm ? l10n.encryptExport : l10n.openEncryptedBackup,
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: _fields(l10n),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }

  List<Widget> _fields(AppLocalizations l10n) {
    return [
      _field(
        controller: _passphrase,
        label: l10n.passphrase,
        validator: _validatePassphrase,
        autofocus: true,
      ),
      if (widget.confirm) ...[
        const SizedBox(height: 12),
        _field(
          controller: _repeat,
          label: l10n.confirmPassphrase,
          validator: _validateRepeat,
        ),
        const SizedBox(height: 16),
        _noRecoveryWarning(l10n),
      ],
    ];
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    bool autofocus = false,
  }) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(labelText: label),
      validator: validator,
    );
  }

  Widget _noRecoveryWarning(AppLocalizations l10n) {
    final error = Theme.of(context).colorScheme.error;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.warning_amber_rounded, size: 20, color: error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.passphraseNoRecovery,
            style:
                Theme.of(context).textTheme.bodySmall?.copyWith(color: error),
          ),
        ),
      ],
    );
  }
}
