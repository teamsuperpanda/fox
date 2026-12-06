import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/note_action_bar.dart';
import 'package:fox/widgets/note_color_picker_dialog.dart';
import 'package:fox/widgets/note_editor_form.dart';
import 'package:fox/widgets/note_folder_picker_dialog.dart';
import 'package:fox/widgets/tags_dialog.dart';
import 'package:uuid/uuid.dart';

class NoteDetailResult {
  const NoteDetailResult({this.changed = false, this.deleted = false});
  final bool changed;
  final bool deleted;
}

enum _SaveState { editing, saving, saved, failed }

class NoteDetailPage extends StatefulWidget {
  const NoteDetailPage({
    required this.controller,
    super.key,
    this.existing,
    this.initialFolderId,
    this.showToolbar = true,
  });
  final Note? existing;

  /// Folder for a new note, e.g. the active folder filter. Ignored when
  /// [existing] is set.
  final String? initialFolderId;
  final NotesController controller;
  final bool showToolbar;

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage>
    with WidgetsBindingObserver {
  static const _snackBarDuration = Duration(seconds: 5);
  static const _autosaveDebounce = Duration(milliseconds: 600);
  static const Uuid _uuid = Uuid();

  /// Code blocks get a monospace style that reads in both themes. Only the
  /// code style is returned here: Quill's editor merges it over its own
  /// defaults, so paragraph and heading styles stay untouched.
  static DefaultStyles _editorStyles(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DefaultStyles(
      code: DefaultTextBlockStyle(
        TextStyle(
          fontFamily: 'monospace',
          fontFamilyFallback: const ['Courier New', 'Courier'],
          fontSize: 14,
          height: 1.4,
          color: colorScheme.onSurface,
        ),
        const HorizontalSpacing(8, 8),
        const VerticalSpacing(4, 4),
        VerticalSpacing.zero,
        BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  late final TextEditingController _titleCtrl;
  late QuillController _contentCtrl;
  late bool _pinned;
  late bool _showToolbar;
  late List<String> _tags;
  late String? _folderId;
  late String? _color;
  late final String _noteId;
  Timer? _autosaveTimer;
  Future<void>? _inFlightWrite;
  String _lastSavedTitle = '';
  String _lastSavedContent = '';
  bool _dirty = false;
  bool _autoSaving = false;
  bool _savedQuietly = false;
  _SaveState _saveState = _SaveState.editing;
  bool _hasPopped = false;

  bool get _saving => _saveState == _SaveState.saving;

  bool get _isBroken =>
      widget.existing?.contentStatus == NoteContentStatus.unparseable;

  @override
  void initState() {
    super.initState();
    _noteId = widget.existing?.id ?? _uuid.v4();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _contentCtrl = QuillController(
      document: widget.existing?.document ?? Document(),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _pinned = widget.existing?.pinned ?? false;
    _showToolbar = widget.showToolbar;
    _tags = List.from(widget.existing?.tags ?? []);
    _folderId = widget.existing?.folderId ?? widget.initialFolderId;
    _color = widget.existing?.color;
    _lastSavedTitle = (widget.existing?.title ?? '').trim();
    _lastSavedContent = (widget.existing?.document.toPlainText() ?? '').trim();
    _titleCtrl.addListener(_onEdited);
    _contentCtrl.addListener(_onEdited);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _autosaveTimer?.cancel();
      unawaited(_autosave());
    }
  }

  void _onEdited() {
    // Quill notifies on selection changes too, so only a real text change
    // counts as an edit worth autosaving.
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.document.toPlainText().trim();
    if (title == _lastSavedTitle && content == _lastSavedContent) return;

    _dirty = true;
    if (_savedQuietly) {
      setState(() => _savedQuietly = false);
    }
    _scheduleAutosave();
  }

  Future<void> _waitForInFlightWrite() async {
    final pending = _inFlightWrite;
    if (pending == null) return;
    try {
      await pending;
    } catch (_) {
      // The explicit save button surfaces errors; discard just waits it out.
    }
  }

  void _scheduleAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(_autosaveDebounce, _autosave);
  }

  Future<bool> _persistNote() async {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.document;
    final plainText = content.toPlainText().trim();
    if (title.isEmpty && plainText.isEmpty) return false;

    await widget.controller.addOrUpdate(
      id: _noteId,
      title: title,
      content: content,
      pinned: _pinned,
      tags: _tags,
      folderId: _folderId,
      color: _color,
    );
    _lastSavedTitle = title;
    _lastSavedContent = plainText;
    // Only clear if nothing changed while the write was in flight.
    if (_titleCtrl.text.trim() == title &&
        _contentCtrl.document.toPlainText().trim() == plainText) {
      _dirty = false;
    }
    return true;
  }

  Future<void> _autosave() async {
    if (!_dirty || _saving) return;
    if (_autoSaving) {
      _scheduleAutosave();
      return;
    }

    _autoSaving = true;
    final write = _persistNote();
    _inFlightWrite = write;
    try {
      final saved = await write;
      if (saved && mounted && !_savedQuietly) {
        setState(() => _savedQuietly = true);
      }
    } catch (_) {
      // Keep the note dirty. The explicit save button surfaces the error.
    } finally {
      _autoSaving = false;
      if (identical(_inFlightWrite, write)) _inFlightWrite = null;
    }
  }

  Future<void> _showTagsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteTagsDialog(
        tags: _tags,
        onChanged: (tags) => setState(() => _tags = tags),
        suggest: (query, exclude) =>
            widget.controller.suggestTags(query, exclude: exclude),
      ),
    );
  }

  Future<void> _showColorPicker() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteColorPickerDialog(
        selected: _color,
        onSelected: (color) => setState(() => _color = color),
      ),
    );
  }

  Future<void> _showFolderPicker() async {
    await showDialog<void>(
      context: context,
      builder: (context) => NoteFolderPickerDialog(
        folders: widget.controller.folders,
        selectedFolderId: _folderId,
        folderLabel: (folder) => widget.controller.folderPath(folder.id),
        onSelected: (folderId) => setState(() => _folderId = folderId),
      ),
    );
  }

  void _popOnce(NavigatorState navigator, NoteDetailResult result) {
    if (_hasPopped) return;
    _hasPopped = true;
    if (navigator.mounted) navigator.pop(result);
  }

  Future<void> _saveAndPop() async {
    if (_isBroken) {
      Navigator.of(context).pop(const NoteDetailResult());
      return;
    }
    if (_saving || _hasPopped) return;
    _autosaveTimer?.cancel();

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final l10n = AppLocalizations.of(context);

    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.document;
    final plainText = content.toPlainText().trim();

    if (title.isEmpty && plainText.isEmpty && widget.existing == null) {
      await _waitForInFlightWrite();
      if (!mounted) return;
      try {
        await widget.controller.remove(_noteId);
      } catch (e) {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(l10n.errorSavingNote(e.toString())),
            backgroundColor: errorColor,
          ),
        );
        return;
      }
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.emptyNoteDiscarded)),
      );
      _popOnce(navigator, const NoteDetailResult());
      return;
    }

    if (title.isEmpty && plainText.isEmpty && widget.existing != null) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(l10n.noteCannotBeEmpty),
          backgroundColor: errorColor,
        ),
      );
      return;
    }

    if (title.characters.length > AppConstants.maxTitleLength) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(l10n.tooLong(AppConstants.maxTitleLength)),
          backgroundColor: errorColor,
        ),
      );
      return;
    }

    if (title.isNotEmpty && plainText.isEmpty) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(l10n.savingTitleOnly),
          duration: _snackBarDuration,
        ),
      );
    }

    setState(() => _saveState = _SaveState.saving);

    try {
      await _persistNote();
      if (!mounted) return;
      setState(() => _saveState = _SaveState.saved);
      _popOnce(navigator, const NoteDetailResult(changed: true));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saveState = _SaveState.failed);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(l10n.errorSavingNote(e.toString())),
          backgroundColor: errorColor,
          action: SnackBarAction(
            label: l10n.retry,
            onPressed: _saveAndPop,
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final l10n = AppLocalizations.of(context);

    final confirmed = await showDeleteConfirmDialog(context);
    if (confirmed != true || !mounted) return;
    _autosaveTimer?.cancel();
    await _waitForInFlightWrite();
    if (!mounted) return;
    try {
      await widget.controller.remove(widget.existing!.id);
      if (!mounted) return;
      navigator.pop(const NoteDetailResult(changed: true, deleted: true));
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(l10n.errorDeletingNote(e.toString())),
          backgroundColor: errorColor,
        ),
      );
    }
  }

  Widget _buildBroken(BuildContext context, AppLocalizations l10n) {
    final raw = widget.existing?.content ?? '';
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.back,
          onPressed: () => Navigator.of(context).pop(const NoteDetailResult()),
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
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: raw));
                  if (!context.mounted) return;
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(content: Text(l10n.rawContentCopied)),
                  );
                },
                icon: const Icon(Icons.copy),
                label: Text(l10n.copyRawContent),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: SelectableText(
                      raw,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _editorBackground(BuildContext context) {
    final noteColor = parseHexColor(_color);
    final theme = Theme.of(context);
    final surface = theme.scaffoldBackgroundColor;
    if (noteColor == null) return surface;
    return noteEditorBackground(
      noteColor: noteColor,
      surface: surface,
      onSurface: theme.colorScheme.onSurface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_isBroken) return _buildBroken(context, l10n);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _saveAndPop();
      },
      child: Scaffold(
        appBar: NoteEditorAppBar(
          pinned: _pinned,
          color: _color,
          folderId: _folderId,
          showToolbar: _showToolbar,
          saved: _savedQuietly,
          onBack: _saving ? null : _saveAndPop,
          onFolder: _showFolderPicker,
          onTags: _showTagsDialog,
          onColor: _showColorPicker,
          onToggleToolbar: () => setState(() => _showToolbar = !_showToolbar),
          onTogglePin: () => setState(() => _pinned = !_pinned),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: NoteActionBar(
          showDelete: widget.existing != null,
          saving: _saving,
          onDelete: _confirmDelete,
          onSave: _saveAndPop,
        ),
        body: AnimatedContainer(
          key: const ValueKey('note-editor-tint'),
          duration: (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
              ? Duration.zero
              : const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          color: _editorBackground(context),
          child: NoteEditorForm(
            titleController: _titleCtrl,
            contentController: _contentCtrl,
            showToolbar: _showToolbar,
            autofocusTitle: widget.existing?.title.isEmpty ?? true,
            autofocusContent: widget.existing?.title.isNotEmpty ?? false,
            contentStyles: _editorStyles(context),
          ),
        ),
      ),
    );
  }
}
