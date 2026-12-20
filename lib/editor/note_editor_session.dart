import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/editor/quill_codec.dart';
import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

/// What an explicit save from the editor did.
enum NoteSaveOutcome {
  /// Written, so the editor can close.
  saved,

  /// A new note was left empty: the draft was removed instead of stored.
  discarded,

  /// An existing note was emptied, which is refused rather than destroying it.
  empty,

  /// Title or tag length is over the limit.
  tooLong,

  /// The write threw; the editor stays open and offers a retry.
  failed,
}

class NoteSaveResult {
  const NoteSaveResult(this.outcome, {this.error});

  final NoteSaveOutcome outcome;
  final Object? error;
}

enum NoteDeleteOutcome { deleted, cancelled, failed }

class NoteDeleteResult {
  const NoteDeleteResult(this.outcome, {this.error});

  final NoteDeleteOutcome outcome;
  final Object? error;
}

/// Editing state for one note: the text controllers, the draft's metadata, the
/// autosave debounce and the explicit save and delete paths.
///
/// Metadata edits (colour, tags, folder, pin) mark the draft dirty too, so the
/// autosave that follows a backgrounding persists them exactly like a text
/// edit does.
class NoteEditorSession extends ChangeNotifier with WidgetsBindingObserver {
  NoteEditorSession({
    required NotesController controller,
    Note? existing,
    String? initialFolderId,
    String? initialTitle,
    String? initialBody,
    bool draftChanges = false,
    bool showToolbar = true,
    ImagePicker? imagePicker,
  })  : _controller = controller,
        _existing = existing,
        _imagePicker = imagePicker,
        noteId = existing?.id ?? _uuid.v4(),
        _pinned = existing?.pinned ?? false,
        _showToolbar = showToolbar,
        _tags = List.of(existing?.tags ?? const <String>[]),
        _folderId = existing?.folderId ?? initialFolderId,
        _color = existing?.color,
        remindAt = existing?.remindAt {
    titleController =
        TextEditingController(text: existing?.title ?? initialTitle ?? '');
    final initialContent = existing?.content ??
        (initialBody == null
            ? ''
            : _codec.fromPlainText(initialBody).deltaJson);
    contentController = QuillController(
      document: _codec.toDocument(initialContent),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _lastSavedSignature = _signature(this);
    // A prefilled share draft, or an unsaved appended body opened on an
    // existing note, is not dirty: nothing autosaves it before the user
    // confirms. The explicit save still writes it.
    if (initialTitle != null || initialBody != null || draftChanges) {
      _writeOnSave = true;
    }
    // Quill notifies on selection changes too, so only a real change of what
    // gets stored counts as an edit worth autosaving. The signature covers the
    // Delta, not the plain text: ticking a checkbox only changes attributes,
    // and that must autosave.
    void onEdited() {
      if (_appendingSharedText) return;
      if (_signature(this) == _lastSavedSignature) return;
      _markDirty();
    }

    titleController.addListener(onEdited);
    contentController.addListener(onEdited);
    WidgetsBinding.instance.addObserver(this);
    if (existing != null) {
      (_openSessions[_controller] ??= {})[noteId] = this;
    }
  }

  static const _autosaveDebounce = Duration(milliseconds: 600);
  static const NoteContentCodec _codec = NoteContentCodec();
  static const Uuid _uuid = Uuid();
  static final Expando<Map<String, NoteEditorSession>> _openSessions =
      Expando();

  final NotesController _controller;
  final Note? _existing;
  final ImagePicker? _imagePicker;

  /// Id the session writes under; a new draft gets a fresh UUID.
  final String noteId;

  late final TextEditingController titleController;
  late final QuillController contentController;

  bool _pinned;
  bool _showToolbar;
  List<String> _tags;
  String? _folderId;
  String? _color;
  DateTime? remindAt;

  Timer? _autosaveTimer;
  Future<void>? _inFlightWrite;
  String _lastSavedSignature = '';
  bool _dirty = false;
  bool _writeOnSave = false;
  bool _autoSaving = false;
  bool _savedQuietly = false;
  bool _saving = false;
  bool _disposed = false;
  bool _deleted = false;
  bool _appendingSharedText = false;

  bool get pinned => _pinned;
  bool get showToolbar => _showToolbar;
  List<String> get tags => _tags;
  String? get folderId => _folderId;
  String? get color => _color;

  /// Whether the last autosave only just landed, so the app bar can say so.
  bool get savedQuietly => _savedQuietly;

  bool get isSaving => _saving;

  void setColor(String? color) {
    if (_color == color) return;
    _color = color;
    _markDirty();
    notifyListeners();
  }

  void setTags(List<String> tags) {
    _tags = tags;
    _markDirty();
    notifyListeners();
  }

  void setFolder(String? folderId) {
    if (_folderId == folderId) return;
    _folderId = folderId;
    _markDirty();
    notifyListeners();
  }

  void togglePin() {
    _pinned = !_pinned;
    _markDirty();
    notifyListeners();
  }

  void setRemindAt(DateTime? value) {
    if (remindAt == value) return;
    remindAt = value;
    _markDirty();
    notifyListeners();
  }

  /// Purely presentational, so it does not dirty the draft.
  void toggleToolbar() {
    _showToolbar = !_showToolbar;
    notifyListeners();
  }

  /// Picks an image and inserts it at the caret. Throws when the pick or the
  /// copy fails, so the page can report it.
  Future<void> insertImage(ImageSource source) async {
    final picked = await (_imagePicker ?? ImagePicker()).pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 90,
      // The app declares no photo permission: PHPicker needs none, while
      // full metadata would request it and terminate the app on iOS.
      requestFullMetadata: false,
    );
    if (picked == null) return;
    final relativePath = await _controller.imageStore.save(picked.path);
    if (_disposed) return;

    final offset = contentController.selection.baseOffset;
    final index = offset < 0
        ? (contentController.document.length - 1).clamp(0, 1 << 31)
        : offset;
    contentController.document.insert(index, BlockEmbed.image(relativePath));
    contentController.updateSelection(
      TextSelection.collapsed(offset: index + 1),
      ChangeSource.local,
    );
  }

  /// Writes the note and reports what happened. [onTitleOnly] runs before the
  /// write so its warning is on screen while the write is in flight.
  Future<NoteSaveResult> save({VoidCallback? onTitleOnly}) async {
    _autosaveTimer?.cancel();
    await _waitForInFlight(_inFlightWrite);
    final title = titleController.text.trim();
    final content = _codec.fromDocument(contentController.document);

    if (title.isEmpty && !content.hasContent) {
      if (_existing != null) {
        return const NoteSaveResult(NoteSaveOutcome.empty);
      }
      await _waitForInFlight(_inFlightWrite);
      if (_disposed) return const NoteSaveResult(NoteSaveOutcome.discarded);
      try {
        await _controller.mutations.deleteNow(noteId);
      } catch (e) {
        return NoteSaveResult(NoteSaveOutcome.failed, error: e);
      }
      return const NoteSaveResult(NoteSaveOutcome.discarded);
    }

    if (title.characters.length > AppConstants.maxTitleLength) {
      return const NoteSaveResult(NoteSaveOutcome.tooLong);
    }

    // A clean draft has nothing to write, so leave the stored note (and its
    // updatedAt) alone. This is what lets archive run on an untouched note
    // without sending it to the top of its folder on restore.
    if (!_dirty && !_writeOnSave) {
      return const NoteSaveResult(NoteSaveOutcome.saved);
    }

    if (title.isNotEmpty && !content.hasContent) onTitleOnly?.call();
    return await _write();
  }

  Future<NoteSaveResult> _write() async {
    _saving = true;
    notifyListeners();
    // An explicit save is a write like an autosave, so anything that waits on
    // `_inFlightWrite` (delete, archive flush) sees it and cannot race it.
    final write = _persistNote();
    _inFlightWrite = write;
    try {
      await write;
      return const NoteSaveResult(NoteSaveOutcome.saved);
    } catch (e) {
      return NoteSaveResult(NoteSaveOutcome.failed, error: e);
    } finally {
      if (identical(_inFlightWrite, write)) _inFlightWrite = null;
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Removes the note, waiting out a write already in flight so the delete is
  /// not resurrected by it.
  Future<NoteDeleteResult> delete() async {
    final id = _existing?.id;
    if (id == null) return const NoteDeleteResult(NoteDeleteOutcome.cancelled);
    _autosaveTimer?.cancel();
    await _waitForInFlight(_inFlightWrite);
    if (_disposed) return const NoteDeleteResult(NoteDeleteOutcome.cancelled);
    try {
      await _controller.mutations.remove(id);
      _deleted = true;
      return const NoteDeleteResult(NoteDeleteOutcome.deleted);
    } catch (e) {
      return NoteDeleteResult(NoteDeleteOutcome.failed, error: e);
    }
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

  /// Appends shared [text] as a new draft body without marking the session
  /// dirty, so it still waits for the user to confirm a save.
  void appendSharedText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final appended = _codec.appendText(
      _codec.fromDocument(contentController.document).deltaJson,
      trimmed,
    );
    _appendingSharedText = true;
    try {
      contentController.document = _codec.toDocument(appended.deltaJson);
    } finally {
      _appendingSharedText = false;
    }
    _writeOnSave = true;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_existing != null) {
      final sessions = _openSessions[_controller];
      if (sessions != null && identical(sessions[noteId], this)) {
        sessions.remove(noteId);
      }
    }
    _autosaveTimer?.cancel();
    // The pane switches notes or crosses the breakpoint by disposing this
    // state, so a pending debounce would drop the last keystrokes. Errors are
    // swallowed: the page is gone, and an invalid draft must not escape as an
    // uncaught async error.
    if (_dirty && !_saving && !_deleted) {
      unawaited(_persistNote().catchError((Object _) => false));
    }
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    titleController.dispose();
    contentController.dispose();
    super.dispose();
  }

  void _markDirty() {
    _dirty = true;
    if (_savedQuietly) {
      _savedQuietly = false;
      notifyListeners();
    }
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(_autosaveDebounce, _autosave);
  }

  Future<bool> _persistNote() async {
    final title = titleController.text.trim();
    final content = _codec.fromDocument(contentController.document);
    final signature = _signature(this);
    if (title.isEmpty && !content.hasContent) return false;
    // A note trashed from the list is no longer active: writing it here would
    // re-create it as a second, active copy.
    if (_existing != null && _controller.findNote(noteId) == null) {
      return false;
    }

    await _controller.mutations.addOrUpdate(
      id: noteId,
      title: title,
      content: content,
      pinned: _pinned,
      tags: _tags,
      folderId: _folderId,
      color: _color,
      remindAt: remindAt,
    );
    _lastSavedSignature = signature;
    _writeOnSave = false;
    // Only clear if nothing changed while the write was in flight, and skip the
    // read once the controllers are torn down.
    if (!_disposed && _signature(this) == signature) _dirty = false;
    return true;
  }

  Future<void> _autosave() async {
    if (!_dirty || _saving) return;
    if (_autoSaving) {
      _autosaveTimer?.cancel();
      _autosaveTimer = Timer(_autosaveDebounce, _autosave);
      return;
    }

    _autoSaving = true;
    final write = _persistNote();
    _inFlightWrite = write;
    try {
      final saved = await write;
      if (saved && !_disposed && !_savedQuietly) {
        _savedQuietly = true;
        notifyListeners();
      }
    } catch (_) {
      // Keep the note dirty. The explicit save button surfaces the error.
    } finally {
      _autoSaving = false;
      if (identical(_inFlightWrite, write)) _inFlightWrite = null;
    }
  }
}

/// The live editor for [noteId], when one is open on [controller].
NoteEditorSession? findOpenNoteSession(
  NotesController controller,
  String noteId,
) =>
    NoteEditorSession._openSessions[controller]?[noteId];

/// Persists the session's unsaved edits now, without closing the editor, so a
/// caller can build on the latest text without racing the pending autosave.
Future<void> persistPendingEdits(NoteEditorSession session) async {
  if (!session._dirty) return;
  session._autosaveTimer?.cancel();
  await _waitForInFlight(session._inFlightWrite);
  if (session._disposed || !session._dirty) return;
  try {
    await session._persistNote();
  } catch (_) {
    // The editor keeps the text; the explicit save reports write errors.
  }
}

/// Everything `_persistNote` writes, so a metadata edit during an in-flight
/// write still leaves the draft dirty.
String _signature(NoteEditorSession session) => jsonEncode({
      'title': session.titleController.text.trim(),
      'content': session.contentController.document.toDelta().toJson(),
      'pinned': session._pinned,
      'tags': session._tags,
      'folderId': session._folderId,
      'color': session._color,
      'remindAt': session.remindAt?.millisecondsSinceEpoch,
    });

/// Drops a new draft without saving it, including a copy the autosave may
/// already have written. An existing note is never removed.
Future<void> discardNewDraft(NoteEditorSession session) async {
  if (session._existing != null) return;
  session._autosaveTimer?.cancel();
  await _waitForInFlight(session._inFlightWrite);
  if (session._disposed) return;
  session._deleted = true;
  try {
    await session._controller.mutations.deleteNow(session.noteId);
  } catch (e) {
    debugPrint('Fox: could not discard the shared draft: $e');
  }
}

/// Waits for an in-flight write without rethrowing; the explicit save button
/// surfaces its own error.
Future<void> _waitForInFlight(Future<void>? pending) async {
  if (pending == null) return;
  try {
    await pending;
  } catch (_) {
    // Discard just waits the write out.
  }
}
