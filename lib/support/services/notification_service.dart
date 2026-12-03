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
  (String, String, int, int, String)? _scheduled;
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

  Future<bool?> permissionEnabled() async {
    return plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.areNotificationsEnabled();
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
    return data.preferences.daily;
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
    _scheduled = null;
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

  static tz.TZDateTime nextDailyTime(tz.TZDateTime now, int hour, int minute) {
    final today = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    return today.isAfter(now)
        ? today
        : tz.TZDateTime(
            now.location,
            now.year,
            now.month,
            now.day + 1,
            hour,
            minute,
          );
  }

  Future<void> _refresh(
    String owner,
    SupportSnapshot data,
    AssessmentOutcomeClassifier policy,
    int epoch,
  ) async {
    final p = data.preferences;
    if (!p.daily) {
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
    // Refresh the device zone after travel / a system timezone change.
    final zone =
        await (zoneLookup?.call() ??
            FlutterTimezone.getLocalTimezone().then((v) => v.identifier));
    tz.setLocalLocation(resolveZone(zone));
    if (epoch != _epoch) return;
    for (final id in [2, 3, 4]) {
      await plugin.cancel(id: id);
    }
    final prefs = await SharedPreferences.getInstance();
    final language = prefs.getString('care.language') ?? 'en';
    final copy = CareLocalizations(Locale(language));
    final schedule = (owner, zone, p.hour, p.minute, language);
    if (schedule == _scheduled || epoch != _epoch) return;
    await plugin.cancel(id: 1);
    _scheduled = null;
    final now = tz.TZDateTime.from(clock?.call() ?? DateTime.now(), tz.local);
    final at = nextDailyTime(now, p.hour, p.minute);
    if (epoch != _epoch || _activeOwner != owner) return;
    await plugin.zonedSchedule(
      id: 1,
      title: 'AutiSense',
      body: copy.text('Your app needs you'),
      scheduledDate: at,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    _scheduled = schedule;
  }
}
