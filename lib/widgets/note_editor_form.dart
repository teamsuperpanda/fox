import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/image_store.dart';
import 'package:fox/widgets/input_counter.dart';
import 'package:fox/widgets/local_image_embed.dart';
import 'package:image_picker/image_picker.dart';

/// Title field plus the optional formatting toolbar and Quill editor.
class NoteEditorForm extends StatelessWidget {
  const NoteEditorForm({
    required this.titleController,
    required this.contentController,
    required this.showToolbar,
    required this.autofocusTitle,
    required this.autofocusContent,
    required this.imageStore,
    required this.onPickImage,
    required this.remindAt,
    required this.onReminder,
    this.onEditLink,
    this.onLaunchUrl,
    this.contentStyles,
    super.key,
  });

  final TextEditingController titleController;
  final QuillController contentController;
  final bool showToolbar;
  final bool autofocusTitle;
  final bool autofocusContent;
  final ImageStore imageStore;
  final ValueChanged<ImageSource> onPickImage;

  /// Adds, edits, removes or visits the link on the current selection. The
  /// toolbar's link button is hidden when this is null.
  final VoidCallback? onEditLink;

  /// Handles a tap on a link in the body, so a scheme can be confirmed first.
  final ValueChanged<String>? onLaunchUrl;

  /// Current note reminder, driving the bell icon in the title row.
  final DateTime? remindAt;
  final VoidCallback onReminder;
  final DefaultStyles? contentStyles;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TitleField(
          controller: titleController,
          autofocus: autofocusTitle,
          hintText: AppLocalizations.of(context).noteTitle,
          remindAt: remindAt,
          onReminder: onReminder,
        ),
        const Divider(height: 1),
        Expanded(child: _editor(context)),
      ],
    );
  }

  Widget _editor(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          if (showToolbar) ...[
            _EditorToolbar(
              controller: contentController,
              imageStore: imageStore,
              onPickImage: onPickImage,
              onEditLink: onEditLink,
            ),
            const SizedBox(height: 8),
          ],
          Expanded(
            child: QuillEditor.basic(
              controller: contentController,
              config: QuillEditorConfig(
                placeholder: AppLocalizations.of(context).startTyping,
                autoFocus: autofocusContent,
                onLaunchUrl: onLaunchUrl,
                customStyles: contentStyles,
                embedBuilders: [LocalImageEmbedBuilder(imageStore)],
                // flutter_quill only taps links on desktop or in a read-only
                // editor; on a phone the editable body long-presses instead,
                // so the tap never reaches onLaunchUrl.
                customRecognizerBuilder: _linkRecognizer,
                // Its default transform prefixes https:// to any unrecognised
                // scheme, which turns obsidian://... into https://obsidian://...
                // and skips the non-web confirmation. openNoteLink validates.
                transformLink: _keepLink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  GestureRecognizer? _linkRecognizer(Attribute attribute, Leaf leaf) {
    final launch = onLaunchUrl;
    final link = attribute.value;
    if (attribute.key != Attribute.link.key ||
        link is! String ||
        launch == null) {
      return null;
    }
    return TapGestureRecognizer()..onTap = () => launch(link);
  }

  static String _keepLink(String link) => link;
}

class _TitleField extends StatelessWidget {
  const _TitleField({
    required this.controller,
    required this.autofocus,
    required this.hintText,
    required this.remindAt,
    required this.onReminder,
  });

  final TextEditingController controller;
  final bool autofocus;
  final String hintText;
  final DateTime? remindAt;
  final VoidCallback onReminder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasReminder = remindAt != null;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _titleInput(context)),
          _ReminderButton(
            hasReminder: hasReminder,
            tooltip: hasReminder ? l10n.editReminder : l10n.setReminder,
            onPressed: onReminder,
          ),
        ],
      ),
    );
  }

  Widget _titleInput(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hintText,
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      style: Theme.of(context).textTheme.headlineSmall,
      autofocus: autofocus,
      maxLength: AppConstants.maxTitleLength,
      maxLengthEnforcement: MaxLengthEnforcement.none,
      buildCounter: inputCounter,
    );
  }
}

class _ReminderButton extends StatelessWidget {
  const _ReminderButton({
    required this.hasReminder,
    required this.tooltip,
    required this.onPressed,
  });

  final bool hasReminder;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(
          hasReminder ? Icons.notifications_active : Icons.notifications_none,
        ),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onPressed,
      ),
    );
  }
}

class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({
    required this.controller,
    required this.imageStore,
    required this.onPickImage,
    this.onEditLink,
  });

  final QuillController controller;
  final ImageStore imageStore;
  final ValueChanged<ImageSource> onPickImage;
  final VoidCallback? onEditLink;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: QuillSimpleToolbar(
            controller: controller,
            config: _config(context),
          ),
        ),
        if (imageStore.isSupported && imageStore.isReady) _imageMenu(context),
      ],
    );
  }

  /// Toolbar layout for the note body: bold, italic, lists, headings and one
  /// code block style, laid out multi-row so a narrow screen wraps instead of
  /// overflowing. Every button not listed here is switched off.
  QuillSimpleToolbarConfig _config(BuildContext context) {
    return QuillSimpleToolbarConfig(
      color: Theme.of(context).appBarTheme.backgroundColor,
      // Multi-row layout stops overflow at 320 px.
      showDividers: false,
      showFontFamily: false,
      showFontSize: false,
      showStrikeThrough: false,
      showInlineCode: false,
      showColorButton: false,
      showBackgroundColorButton: false,
      showLeftAlignment: false,
      showCenterAlignment: false,
      showRightAlignment: false,
      showJustifyAlignment: false,
      showIndent: false,
      // The library's link button is replaced below by a custom one: its edit
      // dialog launches links itself and skips the confirmation.
      showLink: false,
      // One code block style, narrow header menu.
      buttonOptions: QuillSimpleToolbarButtonOptions(
        base: QuillToolbarBaseButtonOptions(
          iconTheme: QuillIconTheme(
            iconButtonSelectedData: IconButtonData(
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.1),
              ),
            ),
          ),
        ),
        selectHeaderStyleDropdownButton:
            QuillToolbarSelectHeaderStyleDropdownButtonOptions(
          attributes: const [
            Attribute.header,
            Attribute.h1,
            Attribute.h2,
            Attribute.h3,
          ],
        ),
      ),
      customButtons: [
        if (onEditLink != null)
          QuillToolbarCustomButtonOptions(
            icon: const Icon(Icons.link),
            tooltip: AppLocalizations.of(context).linkTooltip,
            onPressed: onEditLink,
          ),
      ],
    );
  }

  Widget _imageMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<ImageSource>(
      tooltip: l10n.insertImage,
      icon: const Icon(Icons.image_outlined),
      onSelected: onPickImage,
      itemBuilder: (context) => [
        PopupMenuItem(
          value: ImageSource.camera,
          child: ListTile(
            leading: const Icon(Icons.camera_alt),
            title: Text(l10n.takePhoto),
          ),
        ),
        PopupMenuItem(
          value: ImageSource.gallery,
          child: ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l10n.chooseFromGallery),
          ),
        ),
      ],
    );
  }
}
