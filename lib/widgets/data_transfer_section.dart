import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/export/export_encryption.dart';
import 'package:fox/services/export/export_service.dart';
import 'package:fox/services/export/import_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/storage_usage.dart';
import 'package:fox/widgets/export_passphrase_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// "Data" section on the settings screen: storage usage, export the library to
/// a zip and merge a Fox List backup back in.
///
/// Dependencies are injectable so the flow can be widget tested.
class DataTransferSection extends StatefulWidget {
  const DataTransferSection({
    required this.controller,
    this.exporter,
    this.outputDirectoryProvider,
    this.shareFile,
    this.pickImportFile,
    this.backupDirectoryProvider,
    this.storageUsage,
    super.key,
  });

  final NotesController controller;
  final FoxExporter? exporter;
  final Future<Directory> Function()? outputDirectoryProvider;
  final Future<void> Function(File file)? shareFile;
  final Future<File?> Function()? pickImportFile;
  final Future<Directory> Function()? backupDirectoryProvider;
  final Future<StorageUsage> Function()? storageUsage;

  @override
  State<DataTransferSection> createState() => _DataTransferSectionState();
}

class _DataTransferSectionState extends State<DataTransferSection> {
  bool _exporting = false;
  bool _importing = false;
  bool _encryptExport = false;
  ExportProgress? _progress;
  String? _status;
  bool _statusIsError = false;
  StorageUsage? _usage;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refreshUsage);
    unawaited(_refreshUsage());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refreshUsage);
    super.dispose();
  }

  /// Recomputed on every data change, so the figure follows adds and deletes.
  Future<void> _refreshUsage() async {
    try {
      final read = widget.storageUsage ??
          () => readStorageUsage(widget.controller.imageStore);
      final usage = await read();
      if (!mounted) return;
      setState(() => _usage = usage);
    } catch (error) {
      debugPrint('Storage usage unavailable: $error');
      if (!mounted) return;
      setState(() => _usage = null);
    }
  }

  Settings get _settingsSnapshot => widget.controller.settings;

  /// Reports the outcome inline so the result stays with the action.
  Future<void> _export() async {
    final passphrase = _encryptExport
        ? await showExportPassphraseDialog(context, confirm: true)
        : null;
    if (!mounted || (_encryptExport && passphrase == null)) return;

    final l10n = AppLocalizations.of(context);
    _beginExport();

    final ExportResult result;
    try {
      result = await _runExport(passphrase);
    } catch (error) {
      if (!mounted) return;
      setState(() => _exporting = false);
      await _showFailure(l10n.exportFailed('$error'));
      return;
    }
    if (mounted) _reportExport(result, l10n);
    await _shareOrReport(
      result.archive,
      l10n.exportNotes,
      encrypted: result.encrypted,
    );
  }

  void _beginExport() {
    setState(() {
      _exporting = true;
      _status = null;
      _progress = const ExportProgress(
        completed: 0,
        total: 0,
        stage: 'markdown',
      );
    });
  }

  void _reportExport(ExportResult result, AppLocalizations l10n) {
    setState(() {
      _exporting = false;
      _status = l10n.exportComplete(result.noteCount);
      _statusIsError = false;
    });
  }

  /// A failed share is not a failed export: the file is already on disk.
  Future<void> _shareOrReport(
    File file,
    String subject, {
    required bool encrypted,
  }) async {
    try {
      await _share(file, subject, encrypted: encrypted);
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _status = '${l10n.exportShareFailed('$error')}\n${file.path}';
        _statusIsError = true;
      });
    }
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    final file = await _pickImport();
    if (!mounted || file == null) return;

    final bytes = await _readBackup(file, l10n);
    if (!mounted || bytes == null) return;
    final passphrase = await _passphraseFor(bytes);
    if (!mounted || passphrase == null) return;

    setState(() {
      _importing = true;
      _status = null;
    });
    try {
      final result = await _applyImport(bytes, passphrase);
      if (!mounted) return;
      _reportImport(result, l10n);
    } catch (error) {
      if (!mounted) return;
      setState(() => _importing = false);
      await _showFailure(l10n.importFailed('$error'));
    }
  }

  Future<List<int>?> _readBackup(File file, AppLocalizations l10n) async {
    try {
      return await file.readAsBytes();
    } catch (error) {
      if (mounted) await _showFailure(l10n.importFailed('$error'));
      return null;
    }
  }

  /// Empty for a plain backup, the passphrase for a sealed one, null on cancel.
  Future<String?> _passphraseFor(List<int> bytes) async {
    if (!ExportEncryption.isEncrypted(bytes)) return '';
    if (!mounted) return null;
    return await showExportPassphraseDialog(context, confirm: false);
  }

  void _reportImport(ImportResult result, AppLocalizations l10n) {
    setState(() {
      _importing = false;
      _status = l10n.importComplete(
        result.addedNotes,
        result.updatedNotes,
        result.skippedNotes,
      );
      _statusIsError = false;
    });
  }

  Future<File?> _pickImport() async {
    try {
      return await (widget.pickImportFile ?? _defaultPickImportFile)();
    } catch (error) {
      if (mounted) {
        await _showFailure(AppLocalizations.of(context).importFailed('$error'));
      }
      return null;
    }
  }

  Future<ImportResult> _applyImport(List<int> bytes, String passphrase) async {
    final importer = FoxImporter(
      repository: widget.controller.repository,
      backupDirectory:
          await (widget.backupDirectoryProvider ?? _backupDirectory)(),
      imageStore: widget.controller.imageStore,
      settings: () => widget.controller.settings,
    );
    final result = await importer.importBytes(
      bytes,
      passphrase: passphrase.isEmpty ? null : passphrase,
    );
    await widget.controller.load();
    return result;
  }

  Future<ExportResult> _runExport(String? passphrase) async {
    final exporter = widget.exporter ??
        FoxExporter(imageStore: widget.controller.imageStore);
    final directoryProvider =
        widget.outputDirectoryProvider ?? _defaultOutputDirectory;
    final directory = await directoryProvider();
    return await exporter.export(
      notes: widget.controller.allNotes,
      folders: widget.controller.folders,
      settings: _settingsSnapshot,
      outputDirectory: directory,
      passphrase: passphrase,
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

  Future<void> _share(File file, String subject,
      {required bool encrypted}) async {
    final share = widget.shareFile;
    if (share != null) {
      await share(file);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType:
                encrypted ? 'application/octet-stream' : 'application/zip',
          ),
        ],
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
        _SectionCard(
          children: [
            _buildStorageTile(l10n, colorScheme),
            _buildDivider(colorScheme),
            _buildExportTile(l10n, colorScheme),
            _buildDivider(colorScheme),
            _buildEncryptTile(l10n, colorScheme),
            _buildDivider(colorScheme),
            _buildImportTile(l10n, colorScheme),
            if (_exporting || _importing)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: LinearProgressIndicator(value: _progressFraction),
              ),
            if (_status case final status?) _buildStatus(status, colorScheme),
          ],
        ),
      ],
    );
  }

  Widget _buildDivider(ColorScheme colorScheme) {
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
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

  ListTile _buildStorageTile(AppLocalizations l10n, ColorScheme colorScheme) {
    final usage = _usage;
    return ListTile(
      leading: Icon(Icons.storage_outlined, color: colorScheme.primary),
      title: Text(l10n.storageUsed),
      subtitle: Text(
        usage == null
            ? l10n.storageUsageUnavailable
            : [
                formatStorageBytes(usage.bytes),
                l10n.tagNoteCount(widget.controller.allNotes.length),
                l10n.attachmentCount(usage.attachments),
              ].join(' · '),
      ),
    );
  }

  ListTile _buildImportTile(AppLocalizations l10n, ColorScheme colorScheme) {
    return ListTile(
      leading: Icon(Icons.unarchive_outlined, color: colorScheme.primary),
      title: Text(l10n.importBackup),
      subtitle: Text(
        _importing ? l10n.importInProgress : l10n.importBackupSubtitle,
      ),
      trailing: _importing
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chevron_right),
      onTap: _importing ? null : _import,
    );
  }

  Widget _buildEncryptTile(AppLocalizations l10n, ColorScheme colorScheme) {
    return SwitchListTile(
      secondary: Icon(Icons.lock_outline, color: colorScheme.primary),
      title: Text(l10n.encryptExport),
      subtitle: Text(l10n.encryptExportSubtitle),
      value: _encryptExport,
      onChanged: _exporting || _importing
          ? null
          : (value) => setState(() => _encryptExport = value),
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

Future<Directory> _defaultOutputDirectory() async {
  final documents = await getApplicationDocumentsDirectory();
  return Directory('${documents.path}/exports');
}

Future<Directory> _backupDirectory() async {
  final documents = await getApplicationDocumentsDirectory();
  return Directory('${documents.path}/backups');
}

Future<File?> _defaultPickImportFile() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json', 'zip', 'foxenc'],
  );
  final path = files.isEmpty ? null : files.single.path;
  return path == null ? null : File(path);
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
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
      child: Column(children: children),
    );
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
