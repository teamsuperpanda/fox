import 'dart:math' as math;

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
class NoteEditorForm extends StatefulWidget {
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
  State<NoteEditorForm> createState() => _NoteEditorFormState();
}

class _NoteEditorFormState extends State<NoteEditorForm> {
  // Owned here so a rebuild (for example when autosave toggles the saved
  // indicator) never swaps the editor's focus node and drops body focus back
  // to the title field. QuillEditor.basic would mint a fresh FocusNode each
  // build otherwise.
  final FocusNode _contentFocusNode = FocusNode(debugLabel: 'noteBody');
  final ScrollController _contentScrollController = ScrollController();

  @override
  void dispose() {
    _contentFocusNode.dispose();
    _contentScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TitleField(
          controller: widget.titleController,
          autofocus: widget.autofocusTitle,
          hintText: AppLocalizations.of(context).noteTitle,
          remindAt: widget.remindAt,
          onReminder: widget.onReminder,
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
          if (widget.showToolbar) ...[
            _EditorToolbar(
              controller: widget.contentController,
              imageStore: widget.imageStore,
              onPickImage: widget.onPickImage,
              onEditLink: widget.onEditLink,
            ),
            const SizedBox(height: 8),
          ],
          Expanded(
            child: QuillEditor.basic(
              controller: widget.contentController,
              focusNode: _contentFocusNode,
              scrollController: _contentScrollController,
              config: QuillEditorConfig(
                placeholder: AppLocalizations.of(context).startTyping,
                autoFocus: widget.autofocusContent,
                onLaunchUrl: widget.onLaunchUrl,
                customStyles: widget.contentStyles,
                embedBuilders: [LocalImageEmbedBuilder(widget.imageStore)],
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
    final launch = widget.onLaunchUrl;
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
    final offsets = _verticalOffsets(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: offsets.title),
              child: _titleInput(context),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: offsets.bell),
            child: _ReminderButton(
              hasReminder: hasReminder,
              tooltip: hasReminder ? l10n.editReminder : l10n.setReminder,
              onPressed: onReminder,
            ),
          ),
        ],
      ),
    );
  }

  /// Keeps the bell centred on the first title line: reserve a 48 dp hit
  /// target, and offset whichever of the text line or the button is shorter
  /// so both centres coincide. A wrapped title grows downward from that first
  /// line, so the bell stays on line one at any text scale.
  ({double title, double bell}) _verticalOffsets(BuildContext context) {
    final style = Theme.of(context).textTheme.headlineSmall;
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 24) *
            (style?.height ?? 1.2);
    const buttonSize = 48.0;
    return (
      title: math.max<double>(0, (buttonSize - lineHeight) / 2),
      bell: math.max<double>(0, (lineHeight - buttonSize) / 2),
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
      maxLines: null,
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
    return IconButton(
      tooltip: tooltip,
      icon: Icon(
        hasReminder ? Icons.notifications_active : Icons.notifications_none,
      ),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onPressed,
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

  static const double _rowHeight = 48;
  static const double _buttonSize = 48;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final base = _baseOptions(context);
    return SizedBox(
      height: _rowHeight,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: _scrollButtons(context, l10n, base)),
            ),
          ),
          _moreMenu(context, l10n),
        ],
      ),
    );
  }

  List<Widget> _scrollButtons(
    BuildContext context,
    AppLocalizations l10n,
    QuillToolbarBaseButtonOptions base,
  ) {
    return [
      _compact(
        QuillToolbarToggleStyleButton(
          controller: controller,
          attribute: Attribute.bold,
          baseOptions: base,
        ),
      ),
      _compact(
        QuillToolbarToggleStyleButton(
          controller: controller,
          attribute: Attribute.italic,
          baseOptions: base,
        ),
      ),
      _compact(
        QuillToolbarToggleStyleButton(
          controller: controller,
          attribute: Attribute.underline,
          baseOptions: base,
        ),
      ),
      _compact(
        QuillToolbarSelectHeaderStyleDropdownButton(
          controller: controller,
          baseOptions: base,
          options: const QuillToolbarSelectHeaderStyleDropdownButtonOptions(
            attributes: [
              Attribute.header,
              Attribute.h1,
              Attribute.h2,
              Attribute.h3,
            ],
          ),
        ),
      ),
      _compact(_listButton(base, Attribute.ol)),
      _compact(_listButton(base, Attribute.ul)),
      _compact(
        QuillToolbarToggleCheckListButton(
          controller: controller,
          baseOptions: base,
        ),
      ),
      _compact(QuillToolbarHistoryButton(
        controller: controller,
        isUndo: true,
        baseOptions: base,
      )),
      _compact(QuillToolbarHistoryButton(
        controller: controller,
        isUndo: false,
        baseOptions: base,
      )),
      if (onEditLink != null) _compact(_linkButton(l10n)),
      if (imageStore.isSupported && imageStore.isReady)
        _compact(_imageMenu(context, l10n)),
    ];
  }

  Widget _listButton(QuillToolbarBaseButtonOptions base, Attribute attribute) =>
      QuillToolbarToggleStyleButton(
        controller: controller,
        attribute: attribute,
        baseOptions: base,
      );

  Widget _linkButton(AppLocalizations l10n) => IconButton(
        tooltip: l10n.linkTooltip,
        icon: const Icon(Icons.link, size: 20),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(
          width: _buttonSize,
          height: _buttonSize,
        ),
        onPressed: onEditLink,
      );

  Widget _compact(Widget child) => ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: _buttonSize,
          minHeight: _buttonSize,
        ),
        child: child,
      );

  QuillToolbarBaseButtonOptions _baseOptions(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return QuillToolbarBaseButtonOptions(
      iconSize: 20,
      iconButtonFactor: 1,
      iconTheme: QuillIconTheme(
        iconButtonSelectedData: IconButtonData(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: _buttonSize,
            minHeight: _buttonSize,
          ),
          style: IconButton.styleFrom(
            backgroundColor: primary.withValues(alpha: 0.12),
            // IconButton.filled defaults to onPrimary (white in light mode),
            // which disappears against the pale selected background.
            foregroundColor: primary,
          ),
        ),
        iconButtonUnselectedData: IconButtonData(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: _buttonSize,
            minHeight: _buttonSize,
          ),
        ),
      ),
    );
  }

  Widget _imageMenu(BuildContext context, AppLocalizations l10n) {
    return PopupMenuButton<ImageSource>(
      tooltip: l10n.insertImage,
      padding: EdgeInsets.zero,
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
      child: const SizedBox(
        width: _buttonSize,
        height: _buttonSize,
        child: Icon(Icons.image_outlined, size: 20),
      ),
    );
  }

  Widget _moreMenu(BuildContext context, AppLocalizations l10n) {
    final quill = FlutterQuillLocalizations.of(context);
    return PopupMenuButton<_MoreAction>(
      tooltip: l10n.moreFormatting,
      padding: EdgeInsets.zero,
      onSelected: _applyMore,
      itemBuilder: (context) => _moreItems(quill),
      child: const SizedBox(
        width: _buttonSize,
        height: _buttonSize,
        child: Icon(Icons.more_horiz, size: 22),
      ),
    );
  }

  List<PopupMenuItem<_MoreAction>> _moreItems(
    FlutterQuillLocalizations? quill,
  ) {
    return [
      _moreItem(
        _MoreAction.strikeThrough,
        Icons.format_strikethrough,
        quill?.strikeThrough ?? 'Strikethrough',
      ),
      _moreItem(
        _MoreAction.subscript,
        Icons.subscript,
        quill?.subscript ?? 'Subscript',
      ),
      _moreItem(
        _MoreAction.superscript,
        Icons.superscript,
        quill?.superscript ?? 'Superscript',
      ),
      _moreItem(_MoreAction.quote, Icons.format_quote, quill?.quote ?? 'Quote'),
      _moreItem(
        _MoreAction.codeBlock,
        Icons.code,
        quill?.codeBlock ?? 'Code block',
      ),
      _moreItem(
        _MoreAction.clearFormatting,
        Icons.format_clear,
        quill?.clearFormat ?? 'Clear formatting',
      ),
    ];
  }

  PopupMenuItem<_MoreAction> _moreItem(
    _MoreAction value,
    IconData icon,
    String label,
  ) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  void _applyMore(_MoreAction action) {
    switch (action) {
      case _MoreAction.strikeThrough:
        _toggle(Attribute.strikeThrough);
      case _MoreAction.subscript:
        _toggle(Attribute.subscript);
      case _MoreAction.superscript:
        _toggle(Attribute.superscript);
      case _MoreAction.quote:
        _toggle(Attribute.blockQuote);
      case _MoreAction.codeBlock:
        _toggle(Attribute.codeBlock);
      case _MoreAction.clearFormatting:
        _clearFormatting();
    }
  }

  void _toggle(Attribute attribute) {
    final attributes = controller.getSelectionStyle().attributes;
    final active = attributes.containsKey(attribute.key) &&
        (attribute.value == null ||
            attributes[attribute.key]?.value == attribute.value);
    controller.formatSelection(
      active ? Attribute.clone(attribute, null) : attribute,
    );
  }

  void _clearFormatting() {
    final all = <Attribute>{};
    for (final style in controller.getAllSelectionStyles()) {
      all.addAll(style.attributes.values);
    }
    for (final attribute in all) {
      controller.formatSelection(Attribute.clone(attribute, null));
    }
  }
}

enum _MoreAction {
  strikeThrough,
  subscript,
  superscript,
  quote,
  codeBlock,
  clearFormatting,
}
