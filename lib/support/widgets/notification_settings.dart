import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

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
            setState(
              () => message = 'Notification permission was not granted. You can enable it in system settings later.',
            );
          }
          return;
        }
        final next = NotificationPreferences.fromMap({
          ...p.toMap(),
          ...changes,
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
      title: 'Optional reminders',
      message: 'Notifications use general wording and do not include your child’s name or health results. Daily reminders are planned only for today’s known unfinished activities.',
      child: Column(
        children: [
          for (final entry in {
            'daily': 'Daily exercises',
            'assessment': 'Assessment unlocked',
            'milestone': 'Milestones',
            'insufficient': 'Reflection follow-up',
          }.entries)
            SwitchListTile(
              title: AppText(entry.value),
              value: p.toMap()[entry.key] as bool,
              onChanged: busy || c.busy || c.loading
                  ? null
                  : (value) => save({entry.key: value}),
            ),
          ListTile(
            title: const AppText('Daily reminder time'),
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
          if (message != null) AppText(message!),
        ],
      ),
    );
  }
}
