import 'dart:async';

import 'package:flutter/material.dart';

/// Single place for transient user feedback so every snackbar shares the same
/// layout, duration, placement and error styling.
///
/// The message and its action are laid out by [_FeedbackSnackBarContent]
/// instead of [SnackBar.action]: the stock Material 3 layout hoists the action
/// onto a second row whenever it is wider than 25% of the bar, which on a
/// 360 dp phone makes every labelled action a tall, stacked block.
class FeedbackService {
  const FeedbackService();

  static const Duration duration = Duration(seconds: 5);

  /// Matches [SnackBar]'s own default, for call sites that used a bare
  /// `SnackBar` before this service handled them.
  static const Duration _defaultDuration = Duration(seconds: 4);

  /// Neutral confirmation. Only call this after the write actually succeeded.
  void success(BuildContext context, String message) {
    _show(context, message: message, duration: duration);
  }

  /// Neutral message with no styling or action.
  void message(
    BuildContext context,
    String message, {
    bool replace = false,
    ScaffoldMessengerState? messenger,
  }) {
    _show(
      context,
      message: message,
      duration: _defaultDuration,
      replace: replace,
      messenger: messenger,
    );
  }

  /// Error with an optional retry action.
  void error(
    BuildContext context,
    String message, {
    String? retryLabel,
    VoidCallback? onRetry,
    Duration? duration,
    ScaffoldMessengerState? messenger,
  }) {
    _show(
      context,
      message: message,
      duration: duration ?? FeedbackService.duration,
      error: true,
      actionLabel: retryLabel,
      onAction: onRetry,
      messenger: messenger,
    );
  }

  /// A message with one labelled action that dismisses the bar before running
  /// it, so any new snackbar the action shows stays visible.
  void action(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required FutureOr<void> Function() onAction,
    Duration duration = _defaultDuration,
    bool replace = false,
    ScaffoldMessengerState? messenger,
  }) {
    _show(
      context,
      message: message,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
      replace: replace,
      messenger: messenger,
    );
  }

  /// Undo affordance for a just-performed action.
  ///
  /// The snackbar is replaced rather than stacked, so two deletes can never
  /// leave an older "Undo" pointing at the newest removed note. It is hidden
  /// as soon as the undo runs, whether or not the note was still restorable.
  void undo(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required Future<bool> Function() onUndo,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        _snackBar(
          messenger,
          message: message,
          duration: duration,
          actionLabel: actionLabel,
          onAction: () async {
            await onUndo();
          },
        ),
      );
  }

  void _show(
    BuildContext context, {
    required String message,
    required Duration duration,
    bool error = false,
    String? actionLabel,
    FutureOr<void> Function()? onAction,
    bool replace = true,
    ScaffoldMessengerState? messenger,
  }) {
    final resolved = messenger ?? ScaffoldMessenger.maybeOf(context);
    if (resolved == null) return;
    if (replace) resolved.removeCurrentSnackBar();
    resolved.showSnackBar(
      _snackBar(
        resolved,
        message: message,
        duration: duration,
        error: error,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }

  SnackBar _snackBar(
    ScaffoldMessengerState messenger, {
    required String message,
    required Duration duration,
    bool error = false,
    String? actionLabel,
    FutureOr<void> Function()? onAction,
  }) {
    final hasAction = actionLabel != null && onAction != null;
    return SnackBar(
      duration: duration,
      backgroundColor: error ? _errorColor(messenger.context) : null,
      padding: EdgeInsets.zero,
      content: _FeedbackSnackBarContent(
        message: message,
        actionLabel: hasAction ? actionLabel : null,
        actionColor: error ? _onErrorColor(messenger.context) : null,
        onAction: hasAction
            ? () async {
                // Close this bar before the action runs, so an action that
                // reports a new snackbar (e.g. a retry failing again) keeps it.
                messenger.hideCurrentSnackBar();
                await onAction();
              }
            : null,
      ),
    );
  }

  Color? _errorColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.colorScheme.error;
  }

  Color? _onErrorColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.colorScheme.onError;
  }
}

/// Message plus an optional action, on one centred row when both fit and
/// stacked with the action right-aligned only when they cannot.
class _FeedbackSnackBarContent extends StatelessWidget {
  const _FeedbackSnackBarContent({
    required this.message,
    this.actionLabel,
    this.actionColor,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final Color? actionColor;
  final FutureOr<void> Function()? onAction;

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    final action = onAction;
    if (actionLabel == null || action == null) return _plain(context);
    return _withAction(context, actionLabel, action);
  }

  Widget _plain(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Text(message, style: style),
    );
  }

  Widget _withAction(
    BuildContext context,
    String actionLabel,
    FutureOr<void> Function() action,
  ) {
    final theme = Theme.of(context);
    final defaultStyle = DefaultTextStyle.of(context).style;
    final text = Text(message, style: defaultStyle);
    final actionStyle = theme.textTheme.labelLarge ?? defaultStyle;
    final button = _ActionButton(
      label: actionLabel,
      style: actionStyle,
      color: actionColor,
      onPressed: () => unawaited(Future.sync(action)),
    );
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fits = _fitsOnOneRow(
          constraints.maxWidth,
          scaler,
          Directionality.of(context),
          message: message,
          messageStyle: defaultStyle,
          actionLabel: actionLabel,
          actionStyle: actionStyle,
        );
        return fits ? _oneRow(text, button) : _stacked(text, button);
      },
    );
  }

  bool _fitsOnOneRow(
    double maxWidth,
    TextScaler scaler,
    TextDirection direction, {
    required String message,
    required TextStyle messageStyle,
    required String actionLabel,
    required TextStyle actionStyle,
  }) {
    final available = maxWidth - 32;
    if (available <= 0) return false;
    final textWidth = _measure(message, messageStyle, scaler, direction);
    final actionWidth =
        _measure(actionLabel, actionStyle, scaler, direction) + 24;
    return textWidth + _gap + actionWidth <= available;
  }

  Widget _oneRow(Widget text, Widget action) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
      child: Row(
        children: [
          Expanded(child: text),
          const SizedBox(width: _gap),
          action,
        ],
      ),
    );
  }

  Widget _stacked(Widget text, Widget action) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          const SizedBox(height: 2),
          Align(alignment: AlignmentDirectional.centerEnd, child: action),
        ],
      ),
    );
  }

  double _measure(
    String value,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      maxLines: 1,
      textDirection: direction,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.label,
    required this.style,
    required this.onPressed,
    this.color,
  });

  final String label;
  final TextStyle style;
  final Color? color;
  final VoidCallback onPressed;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  void _handlePressed() {
    if (_pressed) return;
    setState(() => _pressed = true);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final actionColor = widget.color ??
        Theme.of(context).snackBarTheme.actionTextColor ??
        colorScheme.inversePrimary;
    return TextButton(
      onPressed: _pressed ? null : _handlePressed,
      style: TextButton.styleFrom(
        foregroundColor: actionColor,
        textStyle: widget.style.copyWith(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.compact,
      ),
      child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
