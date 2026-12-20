import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';

/// What the editor's reminder dialog returned.
sealed class ReminderDialogResult {
  const ReminderDialogResult();
}

/// Set or replace the reminder with [at].
final class SetReminderResult extends ReminderDialogResult {
  const SetReminderResult(this.at);

  final DateTime at;
}

/// Remove the reminder from the note.
final class ClearReminderResult extends ReminderDialogResult {
  const ClearReminderResult();
}

/// Date and time pickers plus clear reminder for one note.
class ReminderDialog extends StatefulWidget {
  const ReminderDialog({
    super.key,
    this.initial,
    this.clock = DateTime.now,
  });

  final DateTime? initial;
  final DateTime Function() clock;

  @override
  State<ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<ReminderDialog> {
  late DateTime _selected;
  bool _showPastError = false;

  @override
  void initState() {
    super.initState();
    final now = widget.clock();
    final initial = widget.initial;
    _selected = initial != null
        ? DateTime(
            initial.year,
            initial.month,
            initial.day,
            initial.hour,
            initial.minute,
          )
        : DateTime(now.year, now.month, now.day, now.hour + 1, now.minute);
  }

  Future<void> _pickDate() async {
    final l10n = AppLocalizations.of(context);
    final now = widget.clock();
    final today = DateTime(now.year, now.month, now.day);
    final lastDate = DateTime(now.year + 10, 12, 31);
    var initialDate = _selected;
    if (initialDate.isBefore(today)) initialDate = today;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: lastDate,
      helpText: l10n.reminderDate,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selected = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selected.hour,
        _selected.minute,
      );
      _showPastError = false;
    });
  }

  Future<void> _pickTime() async {
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selected),
      helpText: l10n.reminderTime,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selected = DateTime(
        _selected.year,
        _selected.month,
        _selected.day,
        picked.hour,
        picked.minute,
      );
      _showPastError = false;
    });
  }

  void _submit() {
    if (!_selected.isAfter(widget.clock())) {
      setState(() => _showPastError = true);
      return;
    }
    Navigator.of(context).pop(SetReminderResult(_selected));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.reminder),
      content: SingleChildScrollView(child: _content(context, l10n)),
      actions: _actions(context, l10n),
    );
  }

  Widget _content(BuildContext context, AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _dateTile(context, l10n),
        _timeTile(context, l10n),
        if (_showPastError) _pastError(context, l10n),
      ],
    );
  }

  Widget _dateTile(BuildContext context, AppLocalizations l10n) {
    final material = MaterialLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(l10n.reminderDate),
      subtitle: Text(material.formatMediumDate(_selected)),
      trailing: const Icon(Icons.chevron_right),
      onTap: _pickDate,
    );
  }

  Widget _timeTile(BuildContext context, AppLocalizations l10n) {
    final material = MaterialLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.schedule),
      title: Text(l10n.reminderTime),
      subtitle: Text(
        material.formatTimeOfDay(TimeOfDay.fromDateTime(_selected)),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: _pickTime,
    );
  }

  Widget _pastError(BuildContext context, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        l10n.reminderInPast,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  List<Widget> _actions(BuildContext context, AppLocalizations l10n) {
    return [
      if (widget.initial != null)
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(const ClearReminderResult()),
          child: Text(l10n.clearReminder),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(l10n.cancel),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(l10n.setReminder),
      ),
    ];
  }
}
