import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/settings/settings_common.dart';

/// Sort order picker.
class SortSettingsSection extends StatelessWidget {
  const SortSettingsSection({
    required this.controller,
    super.key,
  });

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsSection(
      title: l10n.sortBy,
      children: [
        _tile(context, l10n.dateNewestFirst, SortBy.dateDesc),
        settingsDivider(context),
        _tile(context, l10n.dateOldestFirst, SortBy.dateAsc),
        settingsDivider(context),
        _tile(context, l10n.titleAZ, SortBy.titleAsc),
        settingsDivider(context),
        _tile(context, l10n.titleZA, SortBy.titleDesc),
      ],
    );
  }

  Widget _tile(BuildContext context, String title, SortBy value) {
    return SettingsRadioTile(
      title: title,
      isSelected: controller.sortBy == value,
      onTap: () => _select(context, value),
    );
  }

  Future<void> _select(BuildContext context, SortBy value) async {
    try {
      await controller.setSortBy(value);
    } catch (e) {
      debugPrint('SortSettingsSection: failed to persist sortBy: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
      );
    }
  }
}
