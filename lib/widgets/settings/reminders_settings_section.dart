import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/services/reminder_scheduler.dart';
import 'package:fox/widgets/settings/settings_common.dart';

/// Notification and exact-alarm status, with a route back to system settings
/// so a denied permission can be explained and reversed.
class RemindersSettingsSection extends StatefulWidget {
  const RemindersSettingsSection({required this.scheduler, super.key});

  final ReminderScheduler scheduler;

  @override
  State<RemindersSettingsSection> createState() =>
      _RemindersSettingsSectionState();
}

class _RemindersSettingsSectionState extends State<RemindersSettingsSection>
    with WidgetsBindingObserver {
  ReminderStatus? _status;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final status = await widget.scheduler.status();
      if (!mounted) return;
      setState(() {
        _status = status;
        _failed = false;
      });
    } catch (e) {
      debugPrint('RemindersSettingsSection: failed to read status: $e');
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _open(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('RemindersSettingsSection: could not open settings: $e');
    }
    await _load();
  }

  List<Widget> _children(BuildContext context, AppLocalizations l10n) {
    if (_failed) return _failureTile(l10n);
    final status = _status;
    if (status == null) return _loadingTile();
    if (!status.supported) return _unsupportedTile(l10n);
    return _statusTiles(context, l10n, status);
  }

  List<Widget> _failureTile(AppLocalizations l10n) {
    return [
      ListTile(
        leading: const Icon(Icons.error_outline),
        title: Text(l10n.remindersUnavailable),
        trailing: IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: l10n.retry,
          onPressed: () => unawaited(_load()),
        ),
      ),
    ];
  }

  List<Widget> _loadingTile() {
    return const [
      Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    ];
  }

  List<Widget> _unsupportedTile(AppLocalizations l10n) {
    return [
      ListTile(
        leading: const Icon(Icons.notifications_off_outlined),
        title: Text(l10n.remindersUnsupported),
      ),
    ];
  }

  List<Widget> _statusTiles(
    BuildContext context,
    AppLocalizations l10n,
    ReminderStatus status,
  ) {
    return [
      _notificationsTile(l10n, status),
      settingsDivider(context),
      _notificationSettingsTile(l10n),
      if (status.exactAlarmsUnavailable) ..._exactAlarmTiles(context, l10n),
    ];
  }

  Widget _notificationsTile(AppLocalizations l10n, ReminderStatus status) {
    return ListTile(
      leading: Icon(
        status.notificationsEnabled
            ? Icons.notifications_active_outlined
            : Icons.notifications_off_outlined,
      ),
      title: Text(
        status.notificationsEnabled
            ? l10n.notificationsOn
            : l10n.notificationsOff,
      ),
      subtitle: status.notificationsEnabled
          ? null
          : Text(l10n.notificationsOffExplanation),
    );
  }

  Widget _notificationSettingsTile(AppLocalizations l10n) {
    return ListTile(
      leading: const Icon(Icons.settings_outlined),
      title: Text(l10n.notificationSettings),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => unawaited(_open(widget.scheduler.openNotificationSettings)),
    );
  }

  List<Widget> _exactAlarmTiles(BuildContext context, AppLocalizations l10n) {
    return [
      settingsDivider(context),
      ListTile(
        leading: const Icon(Icons.alarm_off),
        title: Text(l10n.exactAlarmsOff),
        subtitle: Text(l10n.exactAlarmsExplanation),
      ),
      settingsDivider(context),
      ListTile(
        leading: const Icon(Icons.alarm_on),
        title: Text(l10n.exactAlarmSettings),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => unawaited(_open(widget.scheduler.openExactAlarmSettings)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsSection(
      title: l10n.reminders,
      children: _children(context, l10n),
    );
  }
}
