import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/client_review.dart';

import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as zones;

/// Explicit opt-in is effective only in debug builds, never profile/release.
const supportDevelopmentEnabled =
    !clientReviewBuild &&
    kDebugMode &&
    bool.fromEnvironment('ALLOW_DEVELOPMENT_CONTENT');

DateTime readDate(Object? value) => (value as Timestamp).toDate();
bool _zonesReady = false;
tz.Location resolveZone(String id) {
  if (const ['UTC', 'Etc/UTC', 'GMT', 'Etc/GMT'].contains(id)) return tz.UTC;
  if (!_zonesReady) {
    zones.initializeTimeZones();
    _zonesReady = true;
  }
  return tz.getLocation(id);
}

String civilDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime civilDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

class ExerciseItem {
  const ExerciseItem({
    required this.id,
    required this.title,
    required this.domain,
    required this.description,
    required this.minutes,
    this.videoUrl,
    this.development = true,
  });
  final String id, title, domain, description;
  final int minutes;
  final String? videoUrl;
  final bool development;
  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'domain': domain,
    'description': description,
    'minutes': minutes,
    'videoUrl': videoUrl,
    'development': development,
  };
  factory ExerciseItem.fromMap(Map<String, dynamic> d) => ExerciseItem(
    id: d['id'],
    title: d['title'],
    domain: d['domain'],
    description: d['description'],
    minutes: d['minutes'],
    videoUrl: d['videoUrl'],
    development: d['development'],
  );
}

class InterventionCycle {
  InterventionCycle({
    required this.cycleId,
    required this.childId,
    required this.parentId,
    required this.startDate,
    required this.zoneId,
    required this.createdAt,
    required this.schedule,
    this.phaseLevel = 1,
    this.previousCycleId,
    this.contentVersion = 'development-v1',
  });
  final String cycleId, childId, parentId, startDate, zoneId, contentVersion;
  final String? previousCycleId;
  final DateTime createdAt;
  final int phaseLevel;
  final List<List<ExerciseItem>> schedule;
  tz.Location get zone => resolveZone(zoneId);
  DateTime dayDate(int day) {
    final s = DateTime.parse(startDate);
    return tz.TZDateTime(zone, s.year, s.month, s.day + day - 1);
  }

  int calendarDay(DateTime now) =>
      civilDay(tz.TZDateTime.from(now, zone))
          .difference(civilDay(dayDate(1)))
          .inDays +
      1;
  bool unlocked(int day, Map<int, ExerciseDay> days, DateTime now) =>
      day >= 1 &&
      day <= 15 &&
      (day == 1 ||
          calendarDay(now) >= day ||
          days[day - 1]?.complete(schedule[day - 2].length) == true);
  bool assessmentUnlocked(Map<int, ExerciseDay> days, DateTime now) =>
      calendarDay(now) >= 16 || days[15]?.complete(schedule[14].length) == true;
  bool complete(Map<int, ExerciseDay> days) => List.generate(
    15,
    (i) => days[i + 1]?.complete(schedule[i].length) == true,
  ).every((v) => v);
  int currentDay(Map<int, ExerciseDay> days, DateTime now) {
    for (var day = 1; day <= 15; day++) {
      if (unlocked(day, days, now) &&
          days[day]?.complete(schedule[day - 1].length) != true) {
        return day;
      }
    }
    return calendarDay(now).clamp(1, 15);
  }

  Map<String, dynamic> toMap() => {
    'cycleId': cycleId,
    'cycleNumber': int.parse(cycleId.split('-').last),
    'childId': childId,
    'parentId': parentId,
    'phaseLevel': phaseLevel,
    'startDate': startDate,
    'endDate': civilDate(dayDate(15)),
    'zoneId': zoneId,
    'createdAt': Timestamp.fromDate(createdAt),
    'previousCycleId': previousCycleId,
    'contentVersion': contentVersion,
    'exerciseIds': {
      for (var i = 0; i < 15; i++)
        '${i + 1}': schedule[i].map((e) => e.id).toList(),
    },
    'schedule': {
      for (var i = 0; i < 15; i++)
        '${i + 1}': schedule[i].map((e) => e.toMap()).toList(),
    },
    'unlockAt': List.generate(16, (i) => Timestamp.fromDate(dayDate(i + 1))),
  };
  factory InterventionCycle.fromMap(Map<String, dynamic> d) =>
      InterventionCycle(
        cycleId: d['cycleId'],
        childId: d['childId'],
        parentId: d['parentId'],
        phaseLevel: d['phaseLevel'],
        startDate: d['startDate'],
        zoneId: d['zoneId'],
        createdAt: readDate(d['createdAt']),
        previousCycleId: d['previousCycleId'],
        contentVersion: d['contentVersion'],
        schedule: List.generate(
          15,
          (i) => (d['schedule']['${i + 1}'] as List)
              .map((e) => ExerciseItem.fromMap(Map<String, dynamic>.from(e)))
              .toList(),
        ),
      );
}

class ExerciseDay {
  const ExerciseDay({required this.dayNumber, required this.completions});
  final int dayNumber;
  final Map<String, DateTime> completions;
  bool complete(int count) => completions.length == count;
  Map<String, dynamic> toMap() => {
    'dayNumber': dayNumber,
    'completions': completions.map(
      (k, v) => MapEntry(k, Timestamp.fromDate(v)),
    ),
  };
  factory ExerciseDay.fromMap(Map<String, dynamic> d) => ExerciseDay(
    dayNumber: d['dayNumber'],
    completions: (d['completions'] as Map).map(
      (k, v) => MapEntry(k as String, readDate(v)),
    ),
  );
}

class BehavioralAssessment {
  const BehavioralAssessment({
    required this.cycleId,
    required this.answers,
    required this.createdAt,
    this.version = 'development-v1',
  });
  final String cycleId, version;
  final List<int> answers;
  final DateTime createdAt;
  int get total => answers.fold(0, (a, b) => a + b);
  Map<String, int> get domains => {
    for (var i = 0; i < 5; i++)
      assessmentDomains[i]: answers[i * 2] + answers[i * 2 + 1],
  };
  Map<String, dynamic> toMap() => {
    'cycleId': cycleId,
    'version': version,
    'answers': answers,
    'createdAt': Timestamp.fromDate(createdAt),
  };
  factory BehavioralAssessment.fromMap(Map<String, dynamic> d) =>
      BehavioralAssessment(
        cycleId: d['cycleId'],
        answers: List<int>.from(d['answers']),
        createdAt: readDate(d['createdAt']),
        version: d['version'],
      );
}

const assessmentDomains = [
  'Speech',
  'Motor',
  'Cognitive',
  'Social',
  'Emotional Regulation',
];
const developmentQuestions = [
  'During a familiar routine, does your child communicate a need?',
  'Does your child respond to a familiar word or gesture?',
  'Does your child take part in a comfortable movement activity?',
  'Does your child use their hands to explore familiar play materials?',
  'Does your child notice a familiar object during play?',
  'Does your child try a familiar matching or sorting activity?',
  'Does your child take a turn in a shared activity?',
  'Does your child share attention during comfortable play?',
  'Does your child accept familiar support when upset?',
  'Does your child return to a comfortable routine after a pause?',
];

class NotificationPreferences {
  const NotificationPreferences({
    this.daily = false,
    this.assessment = false,
    this.milestone = false,
    this.insufficient = false,
    this.hour = 19,
    this.minute = 0,
  });
  final bool daily, assessment, milestone, insufficient;
  final int hour, minute;
  Map<String, dynamic> toMap() => {
    'daily': daily,
    'assessment': assessment,
    'milestone': milestone,
    'insufficient': insufficient,
    'hour': hour,
    'minute': minute,
  };
  factory NotificationPreferences.fromMap(Map<String, dynamic> d) =>
      NotificationPreferences(
        daily: d['daily'],
        assessment: d['assessment'],
        milestone: d['milestone'],
        insufficient: d['insufficient'],
        hour: d['hour'],
        minute: d['minute'],
      );
}

class SupportSnapshot {
  const SupportSnapshot({
    this.cycles = const [],
    this.days = const {},
    this.assessments = const [],
    this.preferences = const NotificationPreferences(),
    this.fromCache = false,
  });
  final List<InterventionCycle> cycles;
  final Map<String, Map<int, ExerciseDay>> days;
  final List<BehavioralAssessment> assessments;
  final NotificationPreferences preferences;
  final bool fromCache;
  InterventionCycle? get latest => cycles.firstOrNull;
  int get totalExercises => days.values.fold(
    0,
    (n, d) => n + d.values.fold(0, (a, b) => a + b.completions.length),
  );
}
