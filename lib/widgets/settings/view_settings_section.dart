import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/feedback_service.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/widgets/settings/settings_common.dart';

/// List display preferences (tags, previews, alternating rows, FAB animation).
class ViewSettingsSection extends StatelessWidget {
  const ViewSettingsSection({
    required this.controller,
    super.key,
  });

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SettingsSection(
        title: l10n.viewOptions,
        children: [
          SettingsSwitchTile(
            title: l10n.showTags,
            value: controller.showTags,
            onChanged: (val) => _persist(
              context,
              () => controller.setShowTags(val),
            ),
          ),
          settingsDivider(context),
          SettingsSwitchTile(
            title: l10n.showNotePreviews,
            value: controller.showContent,
            onChanged: (val) => _persist(
              context,
              () => controller.setShowContent(val),
            ),
          ),
          settingsDivider(context),
          SettingsSwitchTile(
            title: l10n.alternatingRowColors,
            value: controller.alternatingColors,
            onChanged: (val) => _persist(
              context,
              () => controller.setAlternatingColors(val),
            ),
          ),
          settingsDivider(context),
          SettingsSwitchTile(
            title: l10n.animateAddButton,
            value: controller.fabAnimation,
            onChanged: (val) => _persist(
              context,
              () => controller.setFabAnimation(val),
            ),
          ),
          settingsDivider(context),
          SettingsSwitchTile(
            title: l10n.includeArchivedNotes,
            value: controller.includeArchived,
            onChanged: (val) => _persist(
              context,
              () => controller.setIncludeArchived(val),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _persist(
    BuildContext context,
    Future<void> Function() save,
  ) async {
    try {
      await save();
    } catch (e) {
      debugPrint('ViewSettingsSection: failed to persist preference: $e');
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      const FeedbackService().error(
        context,
        l10n.errorSavingSettings(e.toString()),
        retryLabel: l10n.retry,
        onRetry: () => _persist(context, save),
      );
    }
  }
}
