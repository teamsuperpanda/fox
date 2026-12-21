import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/input_counter.dart';

/// Lists every tag in use with its note count. Tapping a tag filters the note
/// list, and each tag can be renamed (merging duplicates) or deleted.
class TagsDialog extends StatefulWidget {
  const TagsDialog({required this.controller, super.key});
  final NotesController controller;

  @override
  State<TagsDialog> createState() => _TagsDialogState();
}

class _TagsDialogState extends State<TagsDialog> {
  final _tagCtrl = TextEditingController();

  NotesController get controller => widget.controller;

  @override
  void dispose() {
    _tagCtrl.dispose();
    super.dispose();
  }

  Future<void> _addTag() async {
    final l10n = AppLocalizations.of(context);
    final tag = normalizeTag(_tagCtrl.text);
    if (tag.isEmpty) return;
    if (!isWithinLength(tag, AppConstants.maxTagLength)) {
      const FeedbackService().message(
        context,
        l10n.tooLong(AppConstants.maxTagLength),
      );
      return;
    }
    if (controller.tagCounts.containsKey(tag)) {
      const FeedbackService().message(context, l10n.tagAlreadyExists);
      return;
    }
    if (!await controller.mutations.addTag(tag)) return;
    if (!mounted) return;
    setState(_tagCtrl.clear);
  }

  Future<void> _renameTag(String tag) async {
    final l10n = AppLocalizations.of(context);
    final controller = this.controller;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _TagRenameDialog(initialName: tag),
    );
    if (!mounted) return;
    if (newName == null || newName.trim().isEmpty) return;
    if (!isWithinLength(newName.trim(), AppConstants.maxTagLength)) {
      const FeedbackService().message(
        context,
        l10n.tooLong(AppConstants.maxTagLength),
        messenger: messenger,
      );
      return;
    }

    final renamed = await controller.mutations.renameTag(tag, newName);
    if (!mounted) return;
    if (!renamed) return;
    setState(() {});
    // Hide any earlier rename snackbar so its Undo cannot revert this rename.
    messenger?.hideCurrentSnackBar();
    const FeedbackService().action(
      context,
      message: l10n.tagRenamed(newName.trim().toLowerCase()),
      actionLabel: l10n.undo,
      onAction: () async {
        await controller.mutations.undoRenameTag();
        if (!mounted) return;
        setState(() {});
      },
      messenger: messenger,
    );
  }

  Future<void> _deleteTag(String tag) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteTag),
        content: Text(l10n.deleteTagMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.delete,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed ?? false) {
      await controller.mutations.deleteTag(tag);
      if (!mounted) return;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tagCounts = controller.tagCounts;
    return AlertDialog(
      title: Text(l10n.manageTags),
      content: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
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
                    onPressed: _addTag,
                  ),
                ),
                onSubmitted: (_) => _addTag(),
                maxLength: AppConstants.maxTagLength,
                maxLengthEnforcement: MaxLengthEnforcement.none,
                buildCounter: inputCounter,
              ),
              const SizedBox(height: 16),
              if (tagCounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(l10n.noTags),
                )
              else
                for (final entry in tagCounts.entries)
                  Semantics(
                    label: '${l10n.tags}: ${entry.key}',
                    child: ListTile(
                      leading: Icon(
                        Icons.label_outline,
                        color: controller.selectedTag == entry.key
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                      title: Text(entry.key),
                      subtitle: Text(l10n.tagNoteCount(entry.value)),
                      selected: controller.selectedTag == entry.key,
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onTap: entry.value == 0
                          ? null
                          : () {
                              controller.setSelectedTag(
                                controller.selectedTag == entry.key
                                    ? null
                                    : entry.key,
                              );
                              Navigator.of(context).pop();
                            },
                      trailing: PopupMenuButton<String>(
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text(l10n.rename),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(l10n.delete),
                          ),
                        ],
                        onSelected: (action) async {
                          if (action == 'rename') {
                            await _renameTag(entry.key);
                          } else if (action == 'delete') {
                            await _deleteTag(entry.key);
                          }
                        },
                      ),
                    ),
                  ),
            ],
          ),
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

class _TagRenameDialog extends StatefulWidget {
  const _TagRenameDialog({required this.initialName});
  final String initialName;

  @override
  State<_TagRenameDialog> createState() => _TagRenameDialogState();
}

class _TagRenameDialogState extends State<_TagRenameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.renameTag),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(hintText: l10n.tagName),
        maxLength: AppConstants.maxTagLength,
        maxLengthEnforcement: MaxLengthEnforcement.none,
        buildCounter: inputCounter,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.rename),
        ),
      ],
    );
  }
}

/// Tag editor for a single note, used by the note detail page.
class NoteTagsDialog extends StatefulWidget {
  const NoteTagsDialog({
    required this.tags,
    required this.onChanged,
    this.suggest,
    this.allTags,
    super.key,
  });

  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final List<String> Function(String query, List<String> exclude)? suggest;

  /// Every known tag, shown as suggestions while the input is empty so a tag
  /// added in the tag manager can be picked without typing.
  final List<String> Function()? allTags;

  @override
  State<NoteTagsDialog> createState() => _NoteTagsDialogState();
}

class _NoteTagsDialogState extends State<NoteTagsDialog> {
  final _tagCtrl = TextEditingController();
  late List<String> _tags = List.of(widget.tags);
  String _query = '';

  @override
  void dispose() {
    _tagCtrl.dispose();
    super.dispose();
  }

  List<String> get _suggestions {
    if (_query.trim().isEmpty) {
      final all = widget.allTags?.call() ?? const <String>[];
      return all.where((tag) => !_tags.contains(tag)).toList(growable: false);
    }
    return widget.suggest?.call(_query, _tags) ?? const [];
  }

  String? _normalizeTag(String raw) {
    final normalized = normalizeTag(raw);
    if (normalized.isEmpty || _tags.contains(normalized)) return null;
    if (!isWithinLength(normalized, AppConstants.maxTagLength)) {
      const FeedbackService().message(
        context,
        AppLocalizations.of(context).tooLong(AppConstants.maxTagLength),
      );
      return null;
    }
    return normalized;
  }

  void _addTag(String? raw) {
    final tag = _normalizeTag(raw ?? _tagCtrl.text);
    if (tag == null) return;
    final tags = [..._tags, tag];
    widget.onChanged(tags);
    _tagCtrl.clear();
    setState(() {
      _tags = tags;
      _query = '';
    });
  }

  void _removeTag(String tag) {
    final tags = _tags.where((t) => t != tag).toList();
    widget.onChanged(tags);
    setState(() => _tags = tags);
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
            _TagInputField(
              controller: _tagCtrl,
              hintText: l10n.newTag,
              onAdd: () => _addTag(null),
              onChanged: (value) => setState(() => _query = value),
              onSubmitted: _addTag,
            ),
            if (suggestions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _TagSuggestions(tags: suggestions, onAdd: _addTag),
              ),
            const SizedBox(height: 16),
            _SelectedTags(tags: _tags, onRemove: _removeTag),
          ],
        ),
      ),
      actions: [_CloseAction(label: l10n.close)],
    );
  }
}

class _CloseAction extends StatelessWidget {
  const _CloseAction({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).pop(),
      child: Text(label),
    );
  }
}

class _TagInputField extends StatelessWidget {
  const _TagInputField({
    required this.controller,
    required this.hintText,
    required this.onAdd,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final VoidCallback onAdd;
  final ValueChanged<String> onChanged;
  final ValueChanged<String?> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hintText,
        suffixIcon: IconButton(
          icon: const Icon(Icons.add),
          tooltip: AppLocalizations.of(context).newTag,
          onPressed: onAdd,
        ),
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      maxLength: AppConstants.maxTagLength,
      maxLengthEnforcement: MaxLengthEnforcement.none,
      buildCounter: inputCounter,
    );
  }
}

class _TagSuggestions extends StatelessWidget {
  const _TagSuggestions({required this.tags, required this.onAdd});

  final List<String> tags;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: tags
          .map(
            (tag) => ActionChip(
              avatar: const Icon(Icons.label_outline, size: 16),
              label: Text(tag),
              onPressed: () => onAdd(tag),
            ),
          )
          .toList(),
    );
  }
}

class _SelectedTags extends StatelessWidget {
  const _SelectedTags({required this.tags, required this.onRemove});

  final List<String> tags;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: tags
          .map(
            (tag) => Chip(
              label: Text(tag),
              onDeleted: () => onRemove(tag),
            ),
          )
          .toList(),
    );
  }
}
