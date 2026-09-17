import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/widgets.dart' show Locale;

import '../../core/l10n/app_localizations.dart';

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../models/support_models.dart';
import 'assessment_service.dart';
import '../../core/startup/startup_diagnostics.dart';
import 'progress_service.dart';

class SupportNotifications {
  SupportNotifications({
    FlutterLocalNotificationsPlugin? plugin,
    this.zoneLookup,
    this.clock,
  }) : plugin = plugin ?? FlutterLocalNotificationsPlugin();
  final DateTime Function()? clock;
  final Future<String> Function()? zoneLookup;
  static final instance = SupportNotifications();
  final FlutterLocalNotificationsPlugin plugin;
  Future<void>? _initializing;
  String? _activeOwner;
  Future<void> _queue = Future.value();
  int _epoch = 0;
  static const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'care_reminders',
      'Care reminders',
      channelDescription: 'Optional activity reminders',
      importance: Importance.defaultImportance,
    ),
    iOS: DarwinNotificationDetails(),
  );
  Future<void> initialize() =>
      _initializing ??= timedStartup('Notifications init', _initialize)
          .timeout(const Duration(seconds: 10))
          .catchError((Object error) {
            _initializing = null;
            throw error;
          });
  Future<void> _initialize() async {
    zones.initializeTimeZones();
    final zone =
        await (zoneLookup?.call() ??
            FlutterTimezone.getLocalTimezone().then((v) => v.identifier));
    tz.setLocalLocation(resolveZone(zone));
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> requestPermission() async {
    await initialize();
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return await plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  static bool needsReminder(SupportSnapshot data, DateTime now) {
    final c = data.latest;
    if (c == null || !data.preferences.daily || data.fromCache) return false;
    final day = c.calendarDay(now);
    return day >= 1 &&
        day <= 15 &&
        data.days[c.cycleId]?[day]?.complete(c.schedule[day - 1].length) !=
            true;
  }

  Future<void> cancel() {
    ++_epoch;
    _activeOwner = null;
    return _queue = _queue.catchError((Object _) {}).then((_) async {
      await _cancel();
    });
  }

  Future<void> _cancel() async {
    _activeOwner = null;
    await plugin.cancelAll();
  }

  Future<void> refresh(
    String owner,
    SupportSnapshot data,
    AssessmentOutcomeClassifier policy,
  ) {
    final epoch = ++_epoch;
    return _queue = _queue.catchError((Object _) {}).then((_) async {
      if (epoch == _epoch) await _refresh(owner, data, policy, epoch);
    });
  }

  Future<void> _refresh(
    String owner,
    SupportSnapshot data,
    AssessmentOutcomeClassifier policy,
    int epoch,
  ) async {
    final p = data.preferences;
    if (!p.daily && !p.assessment && !p.milestone && !p.insufficient) {
      await _cancel();
      return;
    }
    await initialize();
    if (epoch != _epoch) return;
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null && await android.areNotificationsEnabled() == false) {
      await _cancel();
      return;
    }
    if (_activeOwner != owner) await plugin.cancelAll();
    if (epoch != _epoch) return;
    _activeOwner = owner;
    await plugin.cancel(id: 1);
    // Refresh the device zone after travel / a system timezone change.
    final zone =
        await (zoneLookup?.call() ??
            FlutterTimezone.getLocalTimezone().then((v) => v.identifier));
    tz.setLocalLocation(resolveZone(zone));
    if (epoch != _epoch) return;
    if (!data.preferences.assessment) await plugin.cancel(id: 2);
    if (!data.preferences.milestone) await plugin.cancel(id: 3);
    if (!data.preferences.insufficient) await plugin.cancel(id: 4);
    final prefs = await SharedPreferences.getInstance();
    final copy = CareLocalizations(
      Locale(prefs.getString('care.language') ?? 'en'),
    );
    final now = tz.TZDateTime.from(clock?.call() ?? DateTime.now(), tz.local);
    final at = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      data.preferences.hour,
      data.preferences.minute,
    );
    if (needsReminder(data, now) && at.isAfter(now) && _activeOwner == owner) {
      await plugin.zonedSchedule(
        id: 1,
        title: copy.text('Your daily routine'),
        body: copy.text('Open AutiSense to review unfinished activities.'),
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    final cycle = data.latest;
    if (cycle == null || data.fromCache) return;
    Future<void> once(String event, String message, int id) async {
      final key = 'notice:$owner:$event';
      if (prefs.getBool(key) == true ||
          _activeOwner != owner ||
          epoch != _epoch) {
        return;
      }
      await plugin.show(
        id: id,
        title: 'AutiSense',
        body: copy.text(message),
        notificationDetails: details,
      );
      await prefs.setBool(key, true);
    }

    if (data.preferences.assessment &&
        cycle.assessmentUnlocked(data.days[cycle.cycleId] ?? {}, now) &&
        !data.assessments.any((a) => a.cycleId == cycle.cycleId)) {
      await once(
        'assessment:${cycle.cycleId}',
        'Your activity-cycle reflection is available.',
        2,
      );
    }
    if (data.preferences.milestone) {
      for (final milestone in ProgressService().milestones(data, now)) {
        await once(
          'milestone:$milestone',
          'You have reached an activity milestone. Open the app to view it.',
          3,
        );
      }
    }
    if (data.preferences.insufficient &&
        policy.configured &&
        data.assessments.length >= 2) {
      final latest = data.assessments.last;
      final comparison = AssessmentComparison(
        data.assessments[data.assessments.length - 2],
        latest,
      );
      if (policy.classify(comparison.percent) ==
          AssessmentOutcome.noImprovement) {
        await once(
          'reflection:${latest.cycleId}',
          'Review your development reflection and professional-support options.',
          4,
        );
      }
    }
  }
}
