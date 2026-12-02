import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../widgets/info_card.dart';
import '../models/support_models.dart';
import '../services/notification_service.dart';
import 'support_scope.dart';

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});
  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  String? message;
  bool busy = false;
  bool? permission;
  late final lifecycle = AppLifecycleListener(onResume: checkPermission);

  Future<void> checkPermission() async {
    try {
      final allowed = await SupportNotifications.instance.permissionEnabled();
      if (mounted) setState(() => permission = allowed);
    } catch (_) {
      // The toggle still requests permission when the parent opts in.
    }
  }

  @override
  void initState() {
    super.initState();
    lifecycle;
    checkPermission();
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SupportScope.of(context);
    if (c == null) {
      return const InfoCard(
        title: 'Notifications',
        message: 'Select a child to configure optional reminders.',
      );
    }
    final p = c.data.preferences;
    Future<void> save(Map<String, dynamic> changes) async {
      if (busy) return;
      setState(() {
        busy = true;
        message = null;
      });
      try {
        if (changes.values.any((v) => v == true) &&
            !await SupportNotifications.instance.requestPermission().timeout(
              const Duration(seconds: 20),
            )) {
          if (mounted) {
            setState(() {
              permission = false;
              message = 'Notification permission was not granted. You can enable it in system settings later.';
            });
          }
          return;
        }
        if (changes['daily'] == true && mounted) {
          setState(() => permission = true);
        }
        final next = NotificationPreferences.fromMap({
          ...p.toMap(),
          ...changes,
          'assessment': false,
          'milestone': false,
          'insufficient': false,
        });
        await c.action(
          () => c.repository.preferences(c.parentId, c.childId, next),
        );
        if (c.error != null) throw StateError('Save failed');
        await SupportNotifications.instance
            .refresh('${c.parentId}/${c.childId}', c.data, c.policy)
            .timeout(const Duration(seconds: 15));
      } catch (_) {
        if (mounted) {
          setState(
            () => message = 'Reminder settings or scheduling could not be confirmed. Please retry.',
          );
        }
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }

    return InfoCard(
      title: 'Daily Notifications',
      message: 'Android may delay daily reminders. If notifications are blocked, enable them in your device’s app settings.',
      child: Column(
        children: [
          SwitchListTile(
            title: const AppText('Enable daily notification'),
            value: p.daily && permission != false,
            onChanged: busy || c.busy || c.loading
                ? null
                : (value) => save({'daily': value}),
          ),
          ListTile(
            title: const AppText('Notification time'),
            subtitle: AppText(
              TimeOfDay(hour: p.hour, minute: p.minute).format(context),
            ),
            onTap: busy
                ? null
                : () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: p.hour, minute: p.minute),
                    );
                    if (time != null) {
                      await save({'hour': time.hour, 'minute': time.minute});
                    }
                  },
          ),
          if (permission == false)
            TextButton(
              onPressed: Geolocator.openAppSettings,
              child: const AppText('Open app settings'),
            ),
          if (message != null) AppText(message!),
        ],
      ),
    );
  }
}
