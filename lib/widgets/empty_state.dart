import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.isSearching = false,
    this.hasActiveFilters = false,
    this.isEmptyFolder = false,
    this.actionLabel,
    this.onAction,
  });

  /// When `true`, the widget shows a "no results" message instead of the
  /// default "no notes yet" message.
  final bool isSearching;

  /// Shows the filtered-empty copy when [isSearching] is `false`.
  final bool hasActiveFilters;

  /// Shows the folder-empty copy when neither search nor filters are active.
  final bool isEmptyFolder;

  /// The primary action's label, shown only together with [onAction].
  final String? actionLabel;

  /// The one action that clears the reason the list is empty.
  final VoidCallback? onAction;

  (IconData, String) _content(AppLocalizations l10n) => isSearching
      ? (Icons.search_off, l10n.noNotesMatchSearch)
      : hasActiveFilters
          ? (Icons.filter_alt_off_outlined, l10n.noNotesMatchFilters)
          : isEmptyFolder
              ? (Icons.folder_open, l10n.folderEmpty)
              : (Icons.notes, l10n.noNotesYet);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, message) = _content(l10n);
    final label = actionLabel;
    final action = onAction;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 64,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.4),
            ),
            _EmptyStateText(message: message),
            if (label != null && action != null)
              _EmptyStateAction(label: label, onPressed: action),
          ],
        ),
      ),
    );
  }
}

class _EmptyStateText extends StatelessWidget {
  const _EmptyStateText({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
}

class _EmptyStateAction extends StatelessWidget {
  const _EmptyStateAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: FilledButton.tonal(
          onPressed: onPressed,
          child: Text(label),
        ),
      );
}
