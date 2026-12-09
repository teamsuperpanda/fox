import 'package:flutter/material.dart';
import 'package:fox/data/locale_display_names.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/providers/locale_provider.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/theme/app_theme.dart';
import 'package:fox/widgets/app_version_text.dart';
import 'package:fox/widgets/data_transfer_section.dart';
import 'package:fox/widgets/language_picker_dialog.dart';
import 'package:provider/provider.dart';

class ViewOptionsSheet extends StatefulWidget {
  const ViewOptionsSheet({
    required this.controller,
    required this.accentColorOptions,
    super.key,
  });

  /// Returned by the sheet when the user asks for the About screen, so the
  /// page stays outside this widget layer.
  static const aboutRequest = 'about';

  final NotesController controller;
  final List<Color> accentColorOptions;

  @override
  State<ViewOptionsSheet> createState() => _ViewOptionsSheetState();
}

class _ViewOptionsSheetState extends State<ViewOptionsSheet> {
  Map<String, String> _localeNames = const {};

  /// The sheet covers the page's ScaffoldMessenger, so a failure is reported
  /// in a banner here instead of a SnackBar the user would never see.
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _localeNames = LocaleDisplayNames.names;
  }

  @override
  Widget build(BuildContext context) {
    return StatefulBuilder(
      builder: (context, setDialogState) {
        return Consumer<ThemeProvider>(
          builder: (context, themeProvider, child) {
            final brightness = MediaQuery.platformBrightnessOf(context);
            final isDark = themeProvider.themeMode == ThemeMode.dark ||
                (themeProvider.themeMode == ThemeMode.system &&
                    brightness == Brightness.dark);
            final activeTheme = isDark
                ? AppTheme.dark(themeProvider.accentColor)
                : AppTheme.light(themeProvider.accentColor);

            return Theme(
              data: activeTheme,
              child: child!,
            );
          },
          child: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context);
              final colorScheme = Theme.of(context).colorScheme;

              return Material(
                color: colorScheme.surface,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        _buildHandle(colorScheme),
                        _buildHeader(context, l10n, colorScheme),
                        if (_saveFailed)
                          _buildSaveFailedBanner(context, l10n, colorScheme),
                        const SizedBox(height: 16),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ..._buildSortSection(context, setDialogState),
                                const SizedBox(height: 24),
                                ..._buildViewSection(context, setDialogState),
                                const SizedBox(height: 24),
                                ..._buildAccentSection(context, setDialogState),
                                const SizedBox(height: 24),
                                ..._buildLanguageSection(
                                    context, setDialogState),
                                const SizedBox(height: 24),
                                DataTransferSection(
                                  controller: widget.controller,
                                ),
                                const SizedBox(height: 24),
                                _buildAboutTile(context),
                                const SizedBox(height: 16),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  List<Widget> _buildSortSection(
    BuildContext context,
    StateSetter setDialogState,
  ) {
    final l10n = AppLocalizations.of(context);
    final folderId = widget.controller.selectedFolderId;
    final folderSort =
        folderId != null && folderId != AppConstants.unfiledFolderId;
    final title = folderSort
        ? l10n.sortForFolder(
            widget.controller.getFolderName(folderId) ?? l10n.unknown,
          )
        : l10n.sortBy;
    return [
      _buildSectionHeader(context, title),
      _buildCardGroup(context, [
        _sortRadioTile(
            context, setDialogState, l10n.dateNewestFirst, SortBy.dateDesc),
        _buildDivider(context),
        _sortRadioTile(
            context, setDialogState, l10n.dateOldestFirst, SortBy.dateAsc),
        _buildDivider(context),
        _sortRadioTile(context, setDialogState, l10n.titleAZ, SortBy.titleAsc),
        _buildDivider(context),
        _sortRadioTile(context, setDialogState, l10n.titleZA, SortBy.titleDesc),
      ]),
    ];
  }

  List<Widget> _buildViewSection(
    BuildContext context,
    StateSetter setDialogState,
  ) {
    final l10n = AppLocalizations.of(context);
    return [
      _buildSectionHeader(context, l10n.viewOptions),
      _buildCardGroup(context, [
        _prefSwitchTile(
          context: context,
          setDialogState: setDialogState,
          title: l10n.showTags,
          value: widget.controller.showTags,
          onChanged: (val) => widget.controller.setShowTags(val),
        ),
        _buildDivider(context),
        _prefSwitchTile(
          context: context,
          setDialogState: setDialogState,
          title: l10n.showNotePreviews,
          value: widget.controller.showContent,
          onChanged: (val) => widget.controller.setShowContent(val),
        ),
        _buildDivider(context),
        _prefSwitchTile(
          context: context,
          setDialogState: setDialogState,
          title: l10n.alternatingRowColors,
          value: widget.controller.alternatingColors,
          onChanged: (val) => widget.controller.setAlternatingColors(val),
        ),
        _buildDivider(context),
        _prefSwitchTile(
          context: context,
          setDialogState: setDialogState,
          title: l10n.animateAddButton,
          value: widget.controller.fabAnimation,
          onChanged: (val) => widget.controller.setFabAnimation(val),
        ),
      ]),
    ];
  }

  List<Widget> _buildAccentSection(
    BuildContext context,
    StateSetter setDialogState,
  ) {
    final l10n = AppLocalizations.of(context);
    return [
      _buildSectionHeader(context, l10n.accentColor),
      Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return _buildAccentColorPicker(
              context, themeProvider, setDialogState);
        },
      ),
    ];
  }

  List<Widget> _buildLanguageSection(
    BuildContext context,
    StateSetter setDialogState,
  ) {
    final l10n = AppLocalizations.of(context);
    return [
      _buildSectionHeader(context, l10n.language),
      _buildLanguageSelector(
        context,
        l10n,
        context.read<LocaleProvider>(),
        setDialogState,
      ),
    ];
  }

  void _showSaveFailed() {
    if (!mounted) return;
    setState(() => _saveFailed = true);
  }

  void _clearSaveFailed() {
    if (!mounted || !_saveFailed) return;
    setState(() => _saveFailed = false);
  }

  Widget _buildSaveFailedBanner(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            size: 20,
            color: colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.saveFailed,
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHandle(ColorScheme colorScheme) {
    return Container(
      width: 48,
      height: 5,
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              l10n.viewOptions,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: l10n.close,
            onPressed: () => Navigator.of(context).pop(),
            style: IconButton.styleFrom(
              backgroundColor:
                  colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _buildCardGroup(BuildContext context, List<Widget> children) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context)
              .colorScheme
              .outlineVariant
              .withValues(alpha: 0.5),
        ),
      ),
      color: Theme.of(context)
          .colorScheme
          .surfaceContainerHighest
          .withValues(alpha: 0.3),
      child: Column(children: children),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return ExcludeSemantics(
      child: Divider(
        height: 1,
        thickness: 1,
        indent: 16,
        endIndent: 16,
        color:
            Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _sortRadioTile(
    BuildContext context,
    StateSetter setDialogState,
    String title,
    SortBy value,
  ) {
    return _buildRadioTile(
      context: context,
      title: title,
      value: value,
      groupValue: widget.controller.sortBy,
      onChanged: (val) async {
        _clearSaveFailed();
        try {
          await widget.controller.setSortBy(val);
        } catch (e) {
          _showSaveFailed();
          debugPrint('ViewOptionsSheet: failed to persist sortBy: $e');
        }
        if (!mounted) return;
        setDialogState(() {});
      },
    );
  }

  Widget _prefSwitchTile({
    required BuildContext context,
    required StateSetter setDialogState,
    required String title,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    return _buildSwitchTile(
      context: context,
      title: title,
      value: value,
      onChanged: (val) async {
        _clearSaveFailed();
        try {
          await onChanged(val);
        } catch (e) {
          _showSaveFailed();
          debugPrint('ViewOptionsSheet: failed to persist preference: $e');
        }
        if (!mounted) return;
        setDialogState(() {});
      },
    );
  }

  Widget _buildRadioTile({
    required BuildContext context,
    required String title,
    required SortBy value,
    required SortBy groupValue,
    required Function(SortBy) onChanged,
  }) {
    final isSelected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required BuildContext context,
    required String title,
    required bool value,
    required Function(bool) onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(child: Text(title)),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutTile(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: const Icon(Icons.info_outline),
      title: Text(l10n.about),
      subtitle: const AppVersionText(),
      trailing: const Icon(Icons.chevron_right),
      contentPadding: EdgeInsets.zero,
      onTap: () => Navigator.of(context).pop(ViewOptionsSheet.aboutRequest),
    );
  }

  String _accentColorLabel(AppLocalizations l10n, Color color) {
    switch (color.toARGB32()) {
      case 0xFF8B9A6B:
        return l10n.accentColourSageGreen;
      case 0xFF5B8DBE:
        return l10n.accentColourSteelBlue;
      case 0xFFD4845A:
        return l10n.accentColourTerracotta;
      case 0xFF9B6B9E:
        return l10n.accentColourPlum;
      case 0xFFCB4B4B:
        return l10n.accentColourCrimson;
      case 0xFF4A9B8E:
        return l10n.accentColourTeal;
      case 0xFFD4A843:
        return l10n.accentColourAmberGold;
      case 0xFF6B7B8D:
        return l10n.accentColourSlate;
      case 0xFFE07BA0:
        return l10n.accentColourRose;
      case 0xFF5C6BC0:
        return l10n.accentColourIndigo;
      default:
        return l10n.accentColor;
    }
  }

  Widget _buildAccentColorPicker(
    BuildContext context,
    ThemeProvider themeProvider,
    StateSetter setDialogState,
  ) {
    final currentColor = themeProvider.accentColor;
    final l10n = AppLocalizations.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context)
              .colorScheme
              .outlineVariant
              .withValues(alpha: 0.5),
        ),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 16,
        alignment: WrapAlignment.center,
        children: widget.accentColorOptions.map((color) {
          final isSelected = color.toARGB32() == currentColor.toARGB32();
          return Semantics(
            button: true,
            selected: isSelected,
            label: _accentColorLabel(l10n, color),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                themeProvider.setAccentColor(color);
                setDialogState(() {});
              },
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: isSelected ? 42 : 36,
                    height: isSelected ? 42 : 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.4),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                      border: isSelected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.onSurface,
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check,
                            size: 20,
                            color:
                                ThemeData.estimateBrightnessForColor(color) ==
                                        Brightness.dark
                                    ? Colors.white
                                    : Colors.black,
                          )
                        : null,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLanguageSelector(
    BuildContext context,
    AppLocalizations l10n,
    LocaleProvider localeProvider,
    StateSetter setDialogState,
  ) {
    final currentLocale = localeProvider.locale;
    final currentTag =
        currentLocale != null ? localeToTag(currentLocale) : null;
    final displayText = currentTag != null
        ? (_localeNames[currentTag] ?? currentTag)
        : l10n.systemDefault;

    return Semantics(
      button: true,
      label: l10n.language,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context)
                .colorScheme
                .outlineVariant
                .withValues(alpha: 0.5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final selected = await showDialog<Locale?>(
              context: context,
              builder: (_) => LanguagePickerDialog(
                currentTag: currentTag,
                systemDefaultLabel: l10n.systemDefault,
                searchHintLabel: l10n.search,
              ),
            );
            if (selected == LanguagePickerDialog.sentinelSystemDefault) {
              await localeProvider.setLocale(null);
              if (!mounted) return;
              setDialogState(() {});
            } else if (selected != null) {
              await localeProvider.setLocale(selected);
              if (!mounted) return;
              setDialogState(() {});
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                Icon(Icons.language,
                    size: 22, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    displayText,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
