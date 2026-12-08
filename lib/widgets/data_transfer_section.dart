import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// "Data" section for the view options sheet: export the library to a zip.
///
/// Dependencies are injectable so the flow can be widget tested.
class DataTransferSection extends StatefulWidget {
  const DataTransferSection({
    required this.controller,
    this.exporter,
    this.outputDirectoryProvider,
    this.shareFile,
    super.key,
  });

  final NotesController controller;
  final FoxExporter? exporter;
  final Future<Directory> Function()? outputDirectoryProvider;
  final Future<void> Function(File file)? shareFile;

  @override
  State<DataTransferSection> createState() => _DataTransferSectionState();
}

class _DataTransferSectionState extends State<DataTransferSection> {
  bool _exporting = false;
  ExportProgress? _progress;
  String? _status;
  bool _statusIsError = false;

  Settings get _settingsSnapshot => widget.controller.settings;

  Future<Directory> _defaultOutputDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}/exports');
  }

  /// Reports the outcome inline: a SnackBar would render behind the view
  /// options sheet that hosts this section.
  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _exporting = true;
      _status = null;
      _progress = const ExportProgress(
        completed: 0,
        total: 0,
        stage: 'markdown',
      );
    });

    final ExportResult result;
    try {
      result = await _runExport();
    } catch (error) {
      if (!mounted) return;
      setState(() => _exporting = false);
      await _showFailure(l10n.exportFailed('$error'));
      return;
    }
    // The zip is on disk even if the sheet was dismissed mid-export, so share
    // it first: otherwise the finished file is orphaned with no way to reach it.
    final subject = l10n.exportNotes;
    if (mounted) {
      setState(() {
        _exporting = false;
        _status = l10n.exportComplete(result.noteCount);
        _statusIsError = false;
      });
    }
    await _shareOrReport(result.archive, subject);
  }

  /// A failed share is not a failed export: the zip is already on disk.
  Future<void> _shareOrReport(File file, String subject) async {
    try {
      await _share(file, subject);
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _status = '${l10n.exportShareFailed('$error')}\n${file.path}';
        _statusIsError = true;
      });
    }
  }

  Future<ExportResult> _runExport() async {
    final exporter = widget.exporter ?? FoxExporter();
    final directoryProvider =
        widget.outputDirectoryProvider ?? _defaultOutputDirectory;
    final directory = await directoryProvider();
    return await exporter.export(
      notes: widget.controller.allNotes,
      folders: widget.controller.folders,
      settings: _settingsSnapshot,
      outputDirectory: directory,
      onProgress: (progress) {
        if (mounted) setState(() => _progress = progress);
      },
    );
  }

  Future<void> _showFailure(String message) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _share(File file, String subject) async {
    final share = widget.shareFile;
    if (share != null) {
      await share(file);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/zip')],
        subject: subject,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: l10n.dataSection),
        Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          child: Column(
            children: [
              _buildExportTile(l10n, colorScheme),
              if (_exporting)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: LinearProgressIndicator(value: _progressFraction),
                ),
              if (_status case final status?) _buildStatus(status, colorScheme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatus(String status, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          Icon(
            _statusIsError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: _statusIsError ? colorScheme.error : colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              status,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _statusIsError
                        ? colorScheme.error
                        : colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  ListTile _buildExportTile(AppLocalizations l10n, ColorScheme colorScheme) {
    return ListTile(
      leading: Icon(Icons.archive_outlined, color: colorScheme.primary),
      title: Text(l10n.exportNotes),
      subtitle: Text(
        _exporting ? l10n.exportInProgress : l10n.exportNotesSubtitle,
      ),
      trailing: _exporting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chevron_right),
      onTap: _exporting ? null : _export,
    );
  }

  /// Null until the exporter reports a note count, so the bar stays busy.
  double? get _progressFraction {
    final progress = _progress;
    if (progress == null || progress.total == 0) return null;
    return progress.fraction;
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
