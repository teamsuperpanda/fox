import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/widgets/input_counter.dart';

/// Title field plus the optional formatting toolbar and Quill editor.
class NoteEditorForm extends StatelessWidget {
  const NoteEditorForm({
    required this.titleController,
    required this.contentController,
    required this.showToolbar,
    required this.autofocusTitle,
    required this.autofocusContent,
    this.contentStyles,
    super.key,
  });

  final TextEditingController titleController;
  final QuillController contentController;
  final bool showToolbar;
  final bool autofocusTitle;
  final bool autofocusContent;
  final DefaultStyles? contentStyles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _TitleField(
          controller: titleController,
          autofocus: autofocusTitle,
          hintText: l10n.noteTitle,
        ),
        const Divider(height: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                if (showToolbar) _EditorToolbar(controller: contentController),
                if (showToolbar) const SizedBox(height: 8),
                Expanded(
                  child: QuillEditor.basic(
                    controller: contentController,
                    config: QuillEditorConfig(
                      placeholder: l10n.startTyping,
                      autoFocus: autofocusContent,
                      customStyles: contentStyles,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TitleField extends StatelessWidget {
  const _TitleField({
    required this.controller,
    required this.autofocus,
    required this.hintText,
  });

  final TextEditingController controller;
  final bool autofocus;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: TextField(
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
      ),
    );
  }
}

class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({required this.controller});

  final QuillController controller;

  @override
  Widget build(BuildContext context) {
    return QuillSimpleToolbar(
      controller: controller,
      config: QuillSimpleToolbarConfig(
        color: Theme.of(context).appBarTheme.backgroundColor,
        // Default multi-row layout, so the toolbar wraps
        // instead of overflowing on a 320 px screen.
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
        showListCheck: false,
        showIndent: false,
        showLink: false,
        buttonOptions: _buttonOptions(context),
      ),
    );
  }

  QuillSimpleToolbarButtonOptions _buttonOptions(BuildContext context) {
    return QuillSimpleToolbarButtonOptions(
      base: QuillToolbarBaseButtonOptions(
        iconTheme: QuillIconTheme(
          iconButtonSelectedData: IconButtonData(
            style: IconButton.styleFrom(
              backgroundColor:
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
            ),
          ),
        ),
      ),
      // Headings stay H1-H3 and there is one code block style: both are
      // defaults, and the header dropdown is restricted below.
      selectHeaderStyleDropdownButton:
          QuillToolbarSelectHeaderStyleDropdownButtonOptions(
        attributes: const [
          Attribute.header,
          Attribute.h1,
          Attribute.h2,
          Attribute.h3,
        ],
      ),
    );
  }
}
