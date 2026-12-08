import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.isSearching = false,
    this.hasActiveFilters = false,
  });

  /// When `true`, the widget shows a "no results" message instead of the
  /// default "no notes yet" message.
  final bool isSearching;

  /// When `true` and [isSearching] is `false`, the widget explains that the
  /// active filters match nothing, rather than showing the first-run copy.
  final bool hasActiveFilters;

  /// The icon and message matching the state this widget was built for.
  (IconData, String) _content(AppLocalizations l10n) => isSearching
      ? (Icons.search_off, l10n.noNotesMatchSearch)
      : hasActiveFilters
          ? (Icons.filter_alt_off_outlined, l10n.noNotesMatchFilters)
          : (Icons.notes, l10n.noNotesYet);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, message) = _content(l10n);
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
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
