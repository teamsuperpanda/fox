import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/folder.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/haptics.dart';
import 'package:fox/services/note_search.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/theme/design_tokens.dart';
import 'package:fox/widgets/dialogs.dart';
import 'package:fox/widgets/folder_icon.dart';
import 'package:intl/intl.dart';

InlineSpan _highlightText(
  String text,
  List<String> tokens,
  TextStyle? style,
  Color highlightColor,
) {
  final ranges = findMatchRanges(text, tokens);
  if (ranges.isEmpty) return TextSpan(text: text, style: style);
  final spans = <InlineSpan>[];
  var start = 0;
  for (final range in ranges) {
    if (range.start > start) {
      spans.add(
          TextSpan(text: text.substring(start, range.start), style: style));
    }
    spans.add(TextSpan(
      text: text.substring(range.start, range.end),
      style: style?.copyWith(
        backgroundColor: highlightColor,
      ),
    ));
    start = range.end;
  }
  if (start < text.length) {
    spans.add(TextSpan(text: text.substring(start), style: style));
  }
  return TextSpan(children: spans);
}

class NoteList extends StatelessWidget {
  const NoteList({
    required this.controller,
    required this.notes,
    this.onNoteTap,
    super.key,
  });
  final NotesController controller;
  final List<Note> notes;
  final void Function(Note note)? onNoteTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final highlightColor = colorScheme.tertiaryContainer.withValues(alpha: 0.5);
    final highlightTokens = SearchQuery(controller.searchTerm).tokens;
    final folders = {
      for (final folder in controller.folders) folder.id: folder,
    };

    return ListView.builder(
      itemCount: notes.length,
      itemBuilder: (context, index) => _NoteListTile(
        note: notes[index],
        controller: controller,
        index: index,
        onNoteTap: onNoteTap,
        l10n: l10n,
        folders: folders,
        highlightTokens: highlightTokens,
        highlightColor: highlightColor,
      ),
    );
  }
}

class _NoteListTile extends StatelessWidget {
  const _NoteListTile({
    required this.note,
    required this.controller,
    required this.index,
    required this.onNoteTap,
    required this.l10n,
    required this.folders,
    required this.highlightTokens,
    required this.highlightColor,
  });

  static final _timeFormat = DateFormat.jm();
  static final DateFormat _dateTimeFormat = DateFormat.yMMMd().add_jm();
  static const _bullet = '•';

  static String _formatDate(DateTime dt, AppLocalizations l10n) {
    final now = DateTime.now();
    final sameDay =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (sameDay) {
      return '${l10n.today} $_bullet ${_timeFormat.format(dt)}';
    }
    return _dateTimeFormat.format(dt);
  }

  final Note note;
  final NotesController controller;
  final int index;
  final void Function(Note note)? onNoteTap;
  final AppLocalizations l10n;
  final Map<String, Folder> folders;
  final List<String> highlightTokens;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final noteColor = parseHexColor(note.color);
    final noteFolder = folders[note.folderId];
    final trimmedText = note.plainText.trim();
    final progress = note.checklistProgress;
    final remindAt = note.remindAt;
    final material = MaterialLocalizations.of(context);
    final reminderLabel = remindAt == null
        ? null
        : l10n.reminderAt(
            '${material.formatMediumDate(remindAt)} '
            '${material.formatTimeOfDay(TimeOfDay.fromDateTime(remindAt))}',
          );
    final isArchived = note.archivedAt != null;
    final verticalPadding = controller.listDensity == Settings.compact
        ? DesignTokens.rowPaddingCompact
        : DesignTokens.rowPaddingComfortable;
    return Dismissible(
      key: ValueKey(note.id),
      // Deletion is handled inside confirmDismiss so Dismissible never removes
      // the widget itself — the list updates via notifyListeners instead.
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          final confirmed = await showDeleteConfirmDialog(context);
          if (confirmed != true || !context.mounted) return false;
          await _delete(context);
        } else if (direction == DismissDirection.startToEnd) {
          await _togglePin(context);
        }
        // Never let Dismissible remove the widget: the list updates through
        // the controller, and a failed write leaves the row in place.
        return false;
      },
      // Background for Pin Action (Left to Right)
      background: Container(
        color: colorScheme.tertiary,
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Icon(
              note.pinned ? Icons.push_pin_outlined : Icons.push_pin,
              color: colorScheme.onTertiary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                note.pinned ? l10n.unpin : l10n.pin,
                style: TextStyle(
                  color: colorScheme.onTertiary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
      // Background for Delete Action (Right to Left)
      secondaryBackground: Container(
        color: colorScheme.error,
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: Text(
                l10n.delete,
                style: TextStyle(
                  color: colorScheme.onError,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.delete, color: colorScheme.onError),
          ],
        ),
      ),
      child: LongPressDraggable<Note>(
        data: note,
        feedback: _dragFeedback(context),
        childWhenDragging: Opacity(
          opacity: 0.4,
          child: _dragFeedback(context),
        ),
        child: InkWell(
          onTap: onNoteTap == null ? null : () => onNoteTap!(note),
          child: Container(
            decoration: BoxDecoration(
              color: controller.alternatingColors && index.isEven
                  ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.3)
                  : null,
              border: noteColor != null
                  ? BorderDirectional(
                      start: BorderSide(color: noteColor, width: 4),
                    )
                  : null,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: DesignTokens.spaceLg,
              vertical: verticalPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text.rich(
                        _highlightText(
                          note.title.isEmpty ? l10n.untitled : note.title,
                          highlightTokens,
                          Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.15,
                              ),
                          highlightColor,
                        ),
                      ),
                    ),
                    if (reminderLabel != null) ...[
                      const SizedBox(width: 8),
                      Tooltip(
                        message: reminderLabel,
                        excludeFromSemantics: true,
                        child: Semantics(
                          label: reminderLabel,
                          container: true,
                          child: ExcludeSemantics(
                            child: Icon(
                              Icons.notifications_active_outlined,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (note.pinned) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.push_pin,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                    ],
                    if (isArchived) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.archive_outlined,
                        size: 16,
                        color: colorScheme.outline,
                      ),
                    ],
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, size: 20),
                      onSelected: (value) => value == 'unarchive'
                          ? _unarchive(context)
                          : _archive(context),
                      itemBuilder: (context) => [
                        if (isArchived)
                          PopupMenuItem(
                            value: 'unarchive',
                            child: Text(l10n.unarchive),
                          )
                        else
                          PopupMenuItem(
                            value: 'archive',
                            child: Text(l10n.archive),
                          ),
                      ],
                    ),
                  ],
                ),
                if (controller.showContent && trimmedText.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text.rich(
                    _highlightText(
                      trimmedText,
                      highlightTokens,
                      Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.2,
                          ),
                      highlightColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (progress.total > 0) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.check_box_outlined,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.checklistProgress(
                          progress.done,
                          progress.total,
                        ),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
                if (controller.showTags && note.tags.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: note.tags.map((tag) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer
                              .withValues(alpha: 0.5),
                          borderRadius:
                              BorderRadius.circular(DesignTokens.radiusSm),
                        ),
                        child: Text(
                          tag,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSecondaryContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: DesignTokens.spaceMd),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _formatDate(note.updatedAt, l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colorScheme.outline,
                            ),
                      ),
                    ),
                    if (note.folderId != null) ...[
                      const SizedBox(width: 8),
                      if (noteFolder != null)
                        FolderIcon(
                          noteFolder,
                          size: 12,
                          fallbackIcon: Icons.folder_outlined,
                          fallbackColor: colorScheme.outline,
                        )
                      else
                        Icon(
                          Icons.folder_outlined,
                          size: 12,
                          color: colorScheme.outline,
                        ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          noteFolder?.name ?? l10n.unknown,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colorScheme.outline,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    try {
      await controller.mutations.remove(note.id);
      lightHaptic(enabled: controller.hapticsEnabled);
      if (context.mounted) showUndoDeleteSnackBar(context, controller);
    } catch (e) {
      if (!context.mounted) return;
      const FeedbackService().error(
        context,
        AppLocalizations.of(context).errorDeletingNote(e.toString()),
        retryLabel: AppLocalizations.of(context).retry,
        onRetry: () => _delete(context),
      );
    }
  }

  Future<void> _archive(BuildContext context) async {
    try {
      await controller.mutations.archiveWrites.archive(note.id);
      lightHaptic(enabled: controller.hapticsEnabled);
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      const FeedbackService().undo(
        context,
        message: l10n.noteArchived,
        actionLabel: l10n.undo,
        onUndo: () async {
          try {
            await controller.mutations.archiveWrites.unarchive(note.id);
            return true;
          } catch (_) {
            return false;
          }
        },
      );
    } catch (e) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      const FeedbackService().error(
        context,
        l10n.errorArchivingNote(e.toString()),
        retryLabel: l10n.retry,
        onRetry: () => _archive(context),
      );
    }
  }

  Future<void> _unarchive(BuildContext context) async {
    try {
      await controller.mutations.archiveWrites.unarchive(note.id);
      lightHaptic(enabled: controller.hapticsEnabled);
    } catch (e) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      const FeedbackService().error(
        context,
        l10n.errorUnarchivingNote(e.toString()),
        retryLabel: l10n.retry,
        onRetry: () => _unarchive(context),
      );
    }
  }

  Future<void> _togglePin(BuildContext context) async {
    try {
      await controller.mutations.setPinned(note.id, !note.pinned);
      lightHaptic(enabled: controller.hapticsEnabled);
    } catch (e) {
      if (!context.mounted) return;
      const FeedbackService().error(
        context,
        AppLocalizations.of(context).errorSavingNote(e.toString()),
        retryLabel: AppLocalizations.of(context).retry,
        onRetry: () => _togglePin(context),
      );
    }
  }

  Widget _dragFeedback(BuildContext context) {
    return Material(
      elevation: DesignTokens.elevationRaised,
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Container(
        width: 240,
        padding: const EdgeInsets.all(12),
        child: Text(
          note.title.isEmpty ? l10n.untitled : note.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ),
    );
  }
}
