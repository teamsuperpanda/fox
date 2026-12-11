import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/theme/design_tokens.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.isSearching = false,
    this.hasActiveFilters = false,
  });

  /// When `true`, the widget shows a "no results" message instead of the
  /// default "no notes yet" message.
  final bool isSearching;

  /// Shows the filtered-empty copy when [isSearching] is `false`.
  final bool hasActiveFilters;

  (IconData, String) _content(AppLocalizations l10n) => isSearching
      ? (Icons.search_off, l10n.noNotesMatchSearch)
      : hasActiveFilters
          ? (Icons.filter_alt_off_outlined, l10n.noNotesMatchFilters)
          : (Icons.notes_outlined, l10n.noNotesYet);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, message) = _content(l10n);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.spaceXxl),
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
            const SizedBox(height: DesignTokens.spaceLg),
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
