import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/input_counter.dart';
import 'package:fox/widgets/local_image_embed.dart';
import 'package:image_picker/image_picker.dart';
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
  static const _heroTagDelete = 'delete';
  static const _heroTagSave = 'save';
  static const _codec = NoteContentCodec();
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
      document: _codec.toDocument(widget.existing?.content ?? ''),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _pinned = widget.existing?.pinned ?? false;
    _showToolbar = widget.showToolbar;
    _tags = List.from(widget.existing?.tags ?? []);
    _folderId = widget.existing?.folderId ?? widget.initialFolderId;
    _color = widget.existing?.color;
    _lastSavedTitle = (widget.existing?.title ?? '').trim();
    _lastSavedContent = _contentSignature();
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
    // Quill notifies on selection changes too, so only a real content change
    // counts as an edit worth autosaving. Compare the Delta, not the plain
    // text: ticking a checkbox only changes attributes, and that must
    // autosave.
    final title = _titleCtrl.text.trim();
    final content = _contentSignature();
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

  /// Canonical content fingerprint: the Delta as JSON, so attribute-only
  /// changes (a ticked checkbox) differ from the saved state.
  String _contentSignature() =>
      jsonEncode(_contentCtrl.document.toDelta().toJson());

  void _scheduleAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(_autosaveDebounce, _autosave);
  }

  Future<bool> _persistNote() async {
    final title = _titleCtrl.text.trim();
    final content = _codec.fromDocument(_contentCtrl.document);
    final plainText = content.plainText.trim();
    final signature = _contentSignature();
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
    _lastSavedContent = signature;
    // Only clear if nothing changed while the write was in flight.
    if (_titleCtrl.text.trim() == title && _contentSignature() == signature) {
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
      builder: (context) => _TagsDialog(
        tags: _tags,
        onChanged: (tags) => setState(() => _tags = tags),
        suggest: (query, exclude) =>
            widget.controller.suggestTags(query, exclude: exclude),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final store = widget.controller.imageStore;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 90,
      );
      if (picked == null || !mounted) return;
      final relativePath = await store.save(picked.path);
      if (!mounted) return;
      final offset = _contentCtrl.selection.baseOffset;
      final index = offset < 0
          ? (_contentCtrl.document.length - 1).clamp(0, 1 << 31)
          : offset;
      _contentCtrl.document.insert(index, BlockEmbed.image(relativePath));
      _contentCtrl.updateSelection(
        TextSelection.collapsed(offset: index + 1),
        ChangeSource.local,
      );
    } catch (e) {
      debugPrint('Fox: image insert failed: $e');
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.imageInsertFailed)),
      );
    }
  }

  String _noteColorLabel(AppLocalizations l10n, String hex) {
    switch (hex) {
      case '#FF5252':
        return l10n.noteColourRed;
      case '#FF7043':
        return l10n.noteColourDeepOrange;
      case '#FFCA28':
        return l10n.noteColourAmber;
      case '#66BB6A':
        return l10n.noteColourGreen;
      case '#42A5F5':
        return l10n.noteColourBlue;
      case '#AB47BC':
        return l10n.noteColourPurple;
      case '#8D6E63':
        return l10n.noteColourBrown;
      case '#78909C':
        return l10n.noteColourBlueGrey;
      default:
        return l10n.noColour;
    }
  }

  Future<void> _showColorPicker() async {
    await showDialog(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.noteColour),
          content: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: noteColorOptions.map((hex) {
              final isSelected = _color == hex;
              final displayColor = parseHexColor(hex);
              final checkColor = displayColor == null ||
                      ThemeData.estimateBrightnessForColor(displayColor) ==
                          Brightness.light
                  ? Colors.black
                  : Colors.white;
              return Semantics(
                button: true,
                selected: isSelected,
                label: _noteColorLabel(l10n, hex),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _color = hex.isEmpty ? null : hex);
                    Navigator.of(context).pop();
                  },
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: displayColor ??
                              Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: hex.isEmpty
                            ? Icon(
                                Icons.block,
                                size: 20,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              )
                            : isSelected
                                ? Icon(Icons.check, size: 20, color: checkColor)
                                : null,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Future<void> _showFolderPicker() async {
    await showDialog(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.moveToFolder),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(
                    Icons.notes,
                    color: _folderId == null
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  title: Text(l10n.noFolder),
                  selected: _folderId == null,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onTap: () {
                    setState(() => _folderId = null);
                    Navigator.of(context).pop();
                  },
                ),
                ...widget.controller.folders.map((folder) {
                  return ListTile(
                    leading: Icon(
                      Icons.folder,
                      color: _folderId == folder.id
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(widget.controller.folderPath(folder.id)),
                    selected: _folderId == folder.id,
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    onTap: () {
                      setState(() => _folderId = folder.id);
                      Navigator.of(context).pop();
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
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
    final content = _codec.fromDocument(_contentCtrl.document);
    final plainText = content.plainText.trim();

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
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _saving ? null : _saveAndPop,
            tooltip: l10n.back,
          ),
          actions: [
            if (_savedQuietly)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Tooltip(
                  message: l10n.saved,
                  child: const Icon(Icons.check_circle_outline, size: 20),
                ),
              ),
            IconButton(
              tooltip: l10n.folder,
              icon: Icon(
                  _folderId != null ? Icons.folder : Icons.folder_outlined),
              onPressed: _showFolderPicker,
            ),
            IconButton(
              tooltip: l10n.tags,
              icon: const Icon(Icons.label_outline),
              onPressed: _showTagsDialog,
            ),
            IconButton(
              tooltip: l10n.noteColour,
              icon: _color != null
                  ? Icon(Icons.circle, color: parseHexColor(_color))
                  : const Icon(Icons.palette_outlined),
              onPressed: _showColorPicker,
            ),
            IconButton(
              tooltip: _showToolbar
                  ? l10n.hideFormattingToolbar
                  : l10n.showFormattingToolbar,
              icon: Icon(_showToolbar
                  ? Icons.text_format
                  : Icons.text_format_outlined),
              onPressed: () => setState(() => _showToolbar = !_showToolbar),
            ),
            IconButton(
              tooltip: _pinned ? l10n.unpin : l10n.pin,
              icon: Icon(_pinned ? Icons.push_pin : Icons.push_pin_outlined),
              onPressed: () => setState(() => _pinned = !_pinned),
            ),
          ],
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: widget.existing != null
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.end,
            children: [
              if (widget.existing != null)
                FloatingActionButton(
                  heroTag: _heroTagDelete,
                  tooltip: l10n.delete,
                  backgroundColor: Theme.of(context).colorScheme.error,
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.maybeOf(context);
                    final errorColor = Theme.of(context).colorScheme.error;
                    final l10nLocal = AppLocalizations.of(context);

                    final confirmed = await showDeleteConfirmDialog(context);
                    if (confirmed != true || !context.mounted) return;
                    _autosaveTimer?.cancel();
                    await _waitForInFlightWrite();
                    try {
                      await widget.controller.remove(widget.existing!.id);
                      if (!context.mounted) return;
                      navigator.pop(
                          const NoteDetailResult(changed: true, deleted: true));
                    } catch (e) {
                      messenger?.showSnackBar(
                        SnackBar(
                          content:
                              Text(l10nLocal.errorDeletingNote(e.toString())),
                          backgroundColor: errorColor,
                        ),
                      );
                    }
                  },
                  child: Icon(
                    Icons.delete,
                    color: Theme.of(context).colorScheme.onError,
                  ),
                ),
              FloatingActionButton(
                heroTag: _heroTagSave,
                tooltip: l10n.saveNote,
                onPressed: _saving ? null : _saveAndPop,
                child: _saving
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.save),
              ),
            ],
          ),
        ),
        body: AnimatedContainer(
          key: const ValueKey('note-editor-tint'),
          duration: (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
              ? Duration.zero
              : const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          color: _editorBackground(context),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: TextField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    hintText: l10n.noteTitle,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: Theme.of(context).textTheme.headlineSmall,
                  autofocus: widget.existing?.title.isEmpty ?? true,
                  maxLength: AppConstants.maxTitleLength,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  buildCounter: inputCounter,
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    children: [
                      if (_showToolbar)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: QuillSimpleToolbar(
                                controller: _contentCtrl,
                                config: QuillSimpleToolbarConfig(
                                  color: Theme.of(context)
                                      .appBarTheme
                                      .backgroundColor,
                                  // Default multi-row layout, so the toolbar
                                  // wraps instead of overflowing on a 320 px
                                  // screen.
                                  showDividers: false,
                                  showFontFamily: false,
                                  showFontSize: false,
                                  showStrikeThrough: false,
                                  showInlineCode: false,
                                  showColorButton: false,
                                  showBackgroundColorButton: false,
                                  showLeftAlignment: false,
                                  showCenterAlignment: false,
                                  showRightAlignment: false,
                                  showJustifyAlignment: false,
                                  showIndent: false,
                                  showLink: false,
                                  // Headings stay H1-H3 and there is one code
                                  // block style: both are defaults, and the
                                  // header dropdown is restricted below.
                                  buttonOptions:
                                      QuillSimpleToolbarButtonOptions(
                                    base: QuillToolbarBaseButtonOptions(
                                      iconTheme: QuillIconTheme(
                                        iconButtonSelectedData: IconButtonData(
                                          style: IconButton.styleFrom(
                                            backgroundColor: Theme.of(context)
                                                .colorScheme
                                                .primary
                                                .withValues(alpha: 0.1),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // H1-H3 only; the editor deliberately
                                    // stays a narrow set of block styles.
                                    selectHeaderStyleDropdownButton:
                                        QuillToolbarSelectHeaderStyleDropdownButtonOptions(
                                      attributes: const [
                                        Attribute.header,
                                        Attribute.h1,
                                        Attribute.h2,
                                        Attribute.h3,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (widget.controller.imageStore.isSupported &&
                                widget.controller.imageStore.isReady)
                              PopupMenuButton<ImageSource>(
                                tooltip: l10n.insertImage,
                                icon: const Icon(Icons.image_outlined),
                                onSelected: _pickImage,
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: ImageSource.camera,
                                    child: ListTile(
                                      leading: const Icon(Icons.camera_alt),
                                      title: Text(l10n.takePhoto),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: ImageSource.gallery,
                                    child: ListTile(
                                      leading: const Icon(
                                          Icons.photo_library_outlined),
                                      title: Text(l10n.chooseFromGallery),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      if (_showToolbar) const SizedBox(height: 8),
                      Expanded(
                        child: QuillEditor.basic(
                          controller: _contentCtrl,
                          config: QuillEditorConfig(
                            placeholder: l10n.startTyping,
                            autoFocus:
                                widget.existing?.title.isNotEmpty ?? false,
                            customStyles: _editorStyles(context),
                            embedBuilders: [
                              LocalImageEmbedBuilder(
                                  widget.controller.imageStore),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagsDialog extends StatefulWidget {
  const _TagsDialog(
      {required this.tags, required this.onChanged, this.suggest});
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final List<String> Function(String query, List<String> exclude)? suggest;

  @override
  State<_TagsDialog> createState() => _TagsDialogState();
}

class _TagsDialogState extends State<_TagsDialog> {
  final _tagCtrl = TextEditingController();
  late List<String> _tags = List.of(widget.tags);
  String _query = '';

  @override
  void dispose() {
    _tagCtrl.dispose();
    super.dispose();
  }

  List<String> get _suggestions =>
      widget.suggest?.call(_query, _tags) ?? const [];

  String? _normalizeTag(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty || _tags.contains(normalized)) return null;
    if (normalized.characters.length > AppConstants.maxTagLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).tooLong(AppConstants.maxTagLength),
          ),
        ),
      );
      return null;
    }
    return normalized;
  }

  void _addTag(String? raw) {
    final tag = _normalizeTag(raw ?? _tagCtrl.text);
    if (tag == null) return;
    _tags = [..._tags, tag];
    widget.onChanged(_tags);
    _tagCtrl.clear();
    _query = '';
    setState(() {});
  }

  void _removeTag(String tag) {
    _tags = _tags.where((t) => t != tag).toList();
    widget.onChanged(_tags);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suggestions = _suggestions;
    return AlertDialog(
      title: Text(l10n.manageTags),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _tagCtrl,
              decoration: InputDecoration(
                hintText: l10n.newTag,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: l10n.newTag,
                  onPressed: () => _addTag(null),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
              onSubmitted: _addTag,
              maxLength: AppConstants.maxTagLength,
              maxLengthEnforcement: MaxLengthEnforcement.none,
              buildCounter: inputCounter,
            ),
            if (suggestions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  children: suggestions
                      .map(
                        (tag) => ActionChip(
                          avatar: const Icon(Icons.label_outline, size: 16),
                          label: Text(tag),
                          onPressed: () => _addTag(tag),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: _tags.map((tag) {
                return Chip(
                  label: Text(tag),
                  onDeleted: () => _removeTag(tag),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}
