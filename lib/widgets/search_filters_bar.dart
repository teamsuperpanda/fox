import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/models/search_filters.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:intl/intl.dart';

/// Search scope and filter chips plus the result count. Chips wrap rather than
/// scroll, so every active filter stays reachable on a narrow phone.
class SearchFiltersBar extends StatelessWidget {
  const SearchFiltersBar({required this.controller, super.key});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _buildBar(context),
    );
  }

  Widget _buildBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chips(context, l10n),
        _resultCount(context, l10n),
      ],
    );
  }

  Widget _chips(BuildContext context, AppLocalizations l10n) {
    final filters = controller.filters;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (filters.isActive)
            ActionChip(
              avatar: const Icon(Icons.filter_alt_off_outlined, size: 16),
              label: Text(l10n.clearFilters),
              onPressed: controller.clearFilters,
            ),
          if (controller.selectedFolderId != null &&
              controller.searchTerm.isNotEmpty)
            _scopeChip(l10n),
          _pinnedChip(l10n, filters),
          _archivedChip(context, l10n),
          _tagChip(context, l10n, filters),
          _colorChip(context, l10n, filters),
          _dateChip(context, l10n, filters),
        ],
      ),
    );
  }

  Widget _resultCount(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: Text(
        l10n.searchResultCount(controller.notes.length),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _scopeChip(AppLocalizations l10n) {
    final inFolder = controller.searchScope == SearchScope.folder;
    return FilterChip(
      avatar: Icon(inFolder ? Icons.folder_outlined : Icons.public, size: 16),
      label: Text(inFolder ? l10n.searchScopeFolder : l10n.searchScopeAll),
      selected: inFolder,
      onSelected: (selected) => controller.setSearchScope(
        selected ? SearchScope.folder : SearchScope.all,
      ),
    );
  }

  Widget _pinnedChip(AppLocalizations l10n, SearchFilters filters) {
    return FilterChip(
      avatar: const Icon(Icons.push_pin_outlined, size: 16),
      label: Text(l10n.filterPinned),
      selected: filters.pinnedOnly,
      onSelected: (selected) =>
          controller.setFilters(filters.copyWith(pinnedOnly: selected)),
    );
  }

  /// Search is the one place archived notes would otherwise be invisible: the
  /// toggle lives in the view options, a menu away.
  Widget _archivedChip(BuildContext context, AppLocalizations l10n) {
    return FilterChip(
      avatar: const Icon(Icons.archive_outlined, size: 16),
      label: Text(l10n.archivedNotes),
      selected: controller.includeArchived,
      onSelected: (selected) => _setIncludeArchived(context, l10n, selected),
    );
  }

  /// The settings write rethrows on failure, so the chip would otherwise
  /// spring back with an uncaught async error and no explanation.
  Future<void> _setIncludeArchived(
    BuildContext context,
    AppLocalizations l10n,
    bool selected,
  ) async {
    try {
      await controller.setIncludeArchived(selected);
    } catch (e) {
      if (!context.mounted) return;
      const FeedbackService().error(
        context,
        l10n.errorSavingSettings(e.toString()),
      );
    }
  }

  Widget _tagChip(
    BuildContext context,
    AppLocalizations l10n,
    SearchFilters filters,
  ) {
    final tag = filters.tag;
    if (tag != null) {
      return InputChip(
        avatar: const Icon(Icons.sell_outlined, size: 16),
        label: Text(tag, overflow: TextOverflow.ellipsis),
        deleteButtonTooltipMessage: l10n.clearFilters,
        onDeleted: () =>
            controller.setFilters(filters.copyWith(clearTag: true)),
      );
    }
    final tags = controller.allTags;
    return PopupMenuButton<String>(
      enabled: tags.isNotEmpty,
      tooltip: l10n.filterTag,
      onSelected: (value) =>
          controller.setFilters(filters.copyWith(tag: value)),
      itemBuilder: (context) => [
        for (final value in tags)
          PopupMenuItem<String>(value: value, child: Text(value)),
      ],
      child: Chip(
        avatar: const Icon(Icons.sell_outlined, size: 16),
        label: Text(l10n.filterTag),
      ),
    );
  }

  Widget _colorChip(
    BuildContext context,
    AppLocalizations l10n,
    SearchFilters filters,
  ) {
    final color = filters.color;
    if (color != null) {
      return InputChip(
        avatar: color.isEmpty
            ? const Icon(Icons.block, size: 16)
            : _ColorDot(hex: color),
        label: Text(color.isEmpty ? l10n.noColour : l10n.filterColor),
        deleteButtonTooltipMessage: l10n.clearFilters,
        onDeleted: () =>
            controller.setFilters(filters.copyWith(clearColor: true)),
      );
    }
    return ActionChip(
      avatar: const Icon(Icons.palette_outlined, size: 16),
      label: Text(l10n.filterColor),
      onPressed: () => _pickColor(context, l10n),
    );
  }

  Widget _dateChip(
    BuildContext context,
    AppLocalizations l10n,
    SearchFilters filters,
  ) {
    final from = filters.from;
    final to = filters.to;
    if (from != null || to != null) {
      final format = DateFormat.yMMMd(l10n.localeName);
      return InputChip(
        avatar: const Icon(Icons.date_range, size: 16),
        label: Text(_dateLabel(format, l10n, from, to)),
        deleteButtonTooltipMessage: l10n.clearFilters,
        onDeleted: () =>
            controller.setFilters(filters.copyWith(clearDates: true)),
      );
    }
    return ActionChip(
      avatar: const Icon(Icons.date_range, size: 16),
      label: Text(l10n.filterDateRange),
      onPressed: () => _pickDateRange(context, l10n),
    );
  }

  /// Joins both ends with a localisable word rather than a hardcoded hyphen.
  String _dateLabel(
    DateFormat format,
    AppLocalizations l10n,
    DateTime? from,
    DateTime? to,
  ) {
    if (from != null && to != null) {
      return l10n.dateRangeValue(format.format(from), format.format(to));
    }
    final single = from ?? to;
    return single == null ? '' : format.format(single);
  }

  Future<void> _pickColor(BuildContext context, AppLocalizations l10n) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.filterColor),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: _ColorGrid(
              l10n: l10n,
              onPick: (hex) => Navigator.of(context).pop(hex),
            ),
          ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return;
    controller.setFilters(controller.filters.copyWith(color: selected));
  }

  Future<void> _pickDateRange(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: l10n.filterDateRange,
    );
    if (range == null || !context.mounted) return;
    controller.setFilters(
      SearchFilters.dayRange(range.start, range.end),
    );
  }
}

class _ColorGrid extends StatelessWidget {
  const _ColorGrid({required this.l10n, required this.onPick});

  final AppLocalizations l10n;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        for (final hex in noteColorOptions)
          InkWell(
            onTap: () => onPick(hex),
            customBorder: const CircleBorder(),
            child: Semantics(
              button: true,
              label: noteColorLabel(l10n, hex),
              child: hex.isEmpty
                  ? Icon(
                      Icons.block,
                      size: 32,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )
                  : _ColorDot(hex: hex, size: 32),
            ),
          ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.hex, this.size = 16});

  final String hex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(hex) ?? Theme.of(context).colorScheme.outline;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
    );
  }
}
