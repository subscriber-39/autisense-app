import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/assessment_service.dart';
import 'package:autism_care_app/support/services/exercise_content_service.dart';
import 'package:autism_care_app/support/services/progress_service.dart';
import 'package:autism_care_app/support/services/notification_service.dart';
import 'package:autism_care_app/support/services/report_service.dart';
import 'package:autism_care_app/support/services/support_repository.dart';
import 'package:autism_care_app/support/services/referral_service.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';

InterventionCycle cycleFixture({
  String id = 'cycle-1',
  String start = '2026-03-07',
  String child = 'c',
  String zone = 'America/Chicago',
}) => InterventionCycle(
  cycleId: id,
  parentId: 'p',
  childId: child,
  startDate: start,
  zoneId: zone,
  createdAt: DateTime.utc(2026, 3, 7),
  schedule: List.generate(
    15,
    (_) => List.generate(
      4,
      (i) => ExerciseItem(
        id: 'exercise-${i + 1}',
        title: 'Test fixture activity',
        domain: assessmentDomains[i],
        description: 'Test fixture',
        minutes: 5,
        development: false,
      ),
    ),
  ),
);
ExerciseDay fullDay(int day) => ExerciseDay(
  dayNumber: day,
  completions: {
    for (var i = 1; i <= 4; i++) 'exercise-$i': DateTime.utc(2026, 3, 7),
  },
);

class MemorySupportRepository extends UnavailableSupportRepository {
  SupportSnapshot snapshot = const SupportSnapshot();
  Object? failure;
  int writes = 0;
  Completer<SupportSnapshot>? gate;
  @override
  Future<SupportSnapshot> load(String p, String c) async {
    if (gate != null) return gate!.future;
    if (failure != null) throw failure!;
    return SupportSnapshot(
      cycles: snapshot.cycles
          .where((v) => v.parentId == p && v.childId == c)
          .toList(),
      days: snapshot.days,
      assessments: snapshot.assessments,
      preferences: snapshot.preferences,
    );
  }

  @override
  Future<void> complete(
    InterventionCycle c,
    int day,
    String id,
    DateTime now,
  ) async {
    if (failure != null) throw failure!;
    writes++;
    final days = {...snapshot.days}, byDay = {...?days[c.cycleId]};
    byDay[day] = ExerciseDay(
      dayNumber: day,
      completions: {...?byDay[day]?.completions, id: now},
    );
    days[c.cycleId] = byDay;
    snapshot = SupportSnapshot(
      cycles: snapshot.cycles,
      days: days,
      assessments: snapshot.assessments,
      preferences: snapshot.preferences,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  zones.initializeTimeZones();
  test('Development content generates 15 days with 4 explicit placeholder cards and no videos', () async {
    final schedule = await const DevelopmentExerciseContentService().schedule(
      1,
    );
    expect(schedule.length, 15);
    expect(schedule.every((d) => d.length == 4), true);
    expect(
      schedule
          .expand((d) => d)
          .every((e) => e.development && e.videoUrl == null),
      true,
    );
  });
  test(
    'Cycle round trip uses Firestore-compatible day maps, not nested arrays',
    () {
      final cycle = cycleFixture(), map = cycleFixture().toMap();
      expect(map['schedule'], isA<Map>());
      expect(map['exerciseIds'], isA<Map>());
      expect(InterventionCycle.fromMap(map).toMap(), cycle.toMap());
      expect(map['unlockAt'].length, 16);
    },
  );
  test('Day 1 immediate, day 2 locked, out-of-range days locked', () {
    final cycle = cycleFixture(), now = cycleFixture().dayDate(1);
    expect(cycle.unlocked(1, {}, now), true);
    expect(cycle.unlocked(2, {}, now), false);
    expect(cycle.unlocked(0, {}, now), false);
    expect(cycle.unlocked(16, {}, now), false);
  });
  test('Completing previous day unlocks exactly the next day', () {
    final c = cycleFixture();
    expect(c.unlocked(2, {1: fullDay(1)}, c.dayDate(1)), true);
    expect(c.unlocked(3, {1: fullDay(1)}, c.dayDate(1)), false);
  });
  test('Local calendar midnight unlocks despite DST and missing previous completion', () {
    final c = cycleFixture();
    expect(c.dayDate(3).difference(c.dayDate(2)).inHours, 23);
    expect(c.unlocked(3, {}, c.dayDate(3)), true);
    expect(
      c.unlocked(3, {}, c.dayDate(3).subtract(const Duration(microseconds: 1))),
      false,
    );
  });
  test('DST fall back remains a civil-day comparison', () {
    final c = cycleFixture(start: '2026-10-31');
    expect(c.dayDate(3).difference(c.dayDate(2)).inHours, 25);
    expect(c.calendarDay(c.dayDate(3)), 3);
  });
  test('Assessment opens at Day 16 or when Day 15 finishes', () {
    final c = cycleFixture();
    expect(c.assessmentUnlocked({}, c.dayDate(15)), false);
    expect(c.assessmentUnlocked({}, c.dayDate(16)), true);
    expect(c.assessmentUnlocked({15: fullDay(15)}, c.dayDate(15)), true);
  });
  test('Streak skips unfinished today, resets on missed eligible yesterday, survives restart', () {
    final c = cycleFixture();
    final data = SupportSnapshot(
      cycles: [c],
      days: {
        c.cycleId: {1: fullDay(1), 2: fullDay(2)},
      },
    );
    expect(ProgressService().streak(data, c.dayDate(3)), 2);
    expect(ProgressService().streak(data, c.dayDate(4)), 0);
    final restored = SupportSnapshot(
      cycles: [InterventionCycle.fromMap(c.toMap())],
      days: {
        c.cycleId: {
          1: ExerciseDay.fromMap(fullDay(1).toMap()),
          2: ExerciseDay.fromMap(fullDay(2).toMap()),
        },
      },
    );
    expect(ProgressService().streak(restored, c.dayDate(3)), 2);
  });
  test('Early future-day completions do not inflate today’s streak', () {
    final c = cycleFixture(),
        data = SupportSnapshot(
          cycles: [cycleFixture()],
          days: {
            'cycle-1': {for (var d = 1; d <= 15; d++) d: fullDay(d)},
          },
        );
    expect(ProgressService().streak(data, c.dayDate(1)), 1);
  });
  test(
    'Assessment totals, domain scores, and serialization are deterministic',
    () {
      final a = AssessmentService().score('cycle-1', [
        0,
        1,
        1,
        2,
        2,
        3,
        3,
        0,
        1,
        2,
      ], DateTime.utc(2026));
      expect(a.total, 15);
      expect(a.domains, {
        'Speech': 1,
        'Motor': 3,
        'Cognitive': 5,
        'Social': 3,
        'Emotional Regulation': 3,
      });
      expect(BehavioralAssessment.fromMap(a.toMap()).toMap(), a.toMap());
    },
  );
  test('Assessment rejects incomplete or invalid scale values', () {
    expect(
      () => AssessmentService().score('c', [1], DateTime.now()),
      throwsArgumentError,
    );
    expect(
      () => AssessmentService().score('c', List.filled(10, 4), DateTime.now()),
      throwsArgumentError,
    );
  });
  test(
    'Delta uses comparable assessment baseline, never questionnaire scores',
    () {
      final prior = AssessmentService().score(
        'baseline',
        List.filled(10, 1),
        DateTime(2026),
      );
      final current = AssessmentService().score(
        'cycle-1',
        List.filled(10, 2),
        DateTime(2026),
      );
      expect(AssessmentComparison(prior, current).delta, 10);
      expect(AssessmentComparison(prior, current).percent, 100);
      expect(AssessmentComparison(null, current).percent, isNull);
      expect(
        AssessmentComparison(
          AssessmentService().score(
            'baseline',
            List.filled(10, 0),
            DateTime(2026),
          ),
          current,
        ).percent,
        isNull,
      );
      expect(
        AssessmentComparison(
          BehavioralAssessment(
            cycleId: 'other',
            answers: List.filled(10, 1),
            createdAt: DateTime(2026),
            version: 'other',
          ),
          current,
        ).percent,
        isNull,
      );
    },
  );
  for (final pair in [
    (-15.0, AssessmentOutcome.noImprovement),
    (0.0, AssessmentOutcome.noImprovement),
    (4.999, AssessmentOutcome.noImprovement),
    (5.0, AssessmentOutcome.stable),
    (14.999, AssessmentOutcome.stable),
    (15.0, AssessmentOutcome.improved),
  ]) {
    test('Explicit development mapping boundary ${pair.$1}', () {
      const policy = AssessmentOutcomeClassifier(
        improvedMinPercent: 15,
        stableMinPercent: 5,
        version: 'development-assumption-v1',
      );
      expect(policy.classify(pair.$1), pair.$2);
    });
  }
  test('Unapproved/overlapping/missing configuration and missing percent produce no outcome', () async {
    expect(const AssessmentOutcomeClassifier().classify(20), isNull);
    expect(
      const AssessmentOutcomeClassifier(
        improvedMinPercent: 5,
        stableMinPercent: 15,
        version: 'bad',
      ).configured,
      false,
    );
    if (!const bool.fromEnvironment('ALLOW_DEVELOPMENT_CONTENT')) {
      expect((await AssessmentOutcomeClassifier.load()).configured, false);
    }
    expect(
      const AssessmentOutcomeClassifier(
        improvedMinPercent: 15,
        stableMinPercent: 5,
        version: 'test',
      ).classify(null),
      isNull,
    );
  });
  test('Same-phase progression never invents an upgrade or permits unavailable outcome', () {
    final p = SamePhaseProgression();
    expect(p.nextPhase(2, AssessmentOutcome.improved), 2);
    expect(p.nextPhase(2, AssessmentOutcome.stable), 2);
    expect(p.nextPhase(2, null), isNull);
    expect(p.nextPhase(2, AssessmentOutcome.noImprovement), isNull);
  });
  test('Completion is optimistic and duplicate calls do not create duplicate records', () async {
    final repo = MemorySupportRepository()
      ..snapshot = SupportSnapshot(cycles: [cycleFixture()]);
    final c = SupportController(repository: repo, parentId: 'p', childId: 'c');
    await c.load();
    await c.complete(1, 'exercise-1', cycleFixture().dayDate(1));
    await c.complete(1, 'exercise-1', cycleFixture().dayDate(1));
    expect(repo.writes, 1);
    expect(c.data.totalExercises, 1);
    c.dispose();
  });
  test('Failed completion rolls back and reports a retryable error', () async {
    final repo = MemorySupportRepository()
      ..snapshot = SupportSnapshot(cycles: [cycleFixture()]);
    final c = SupportController(repository: repo, parentId: 'p', childId: 'c');
    await c.load();
    repo.failure = StateError('Offline');
    await c.complete(1, 'exercise-1', cycleFixture().dayDate(1));
    expect(c.error, isNotNull);
    expect(c.data.totalExercises, 0);
    c.dispose();
  });
  test('Hung support read ends loading at deadline and late completion cannot replace disposed state', () async {
    final repo = MemorySupportRepository()..gate = Completer<SupportSnapshot>();
    final c = SupportController(
      repository: repo,
      parentId: 'p',
      childId: 'c',
      timeout: const Duration(milliseconds: 5),
    );
    await c.load();
    expect(c.loading, false);
    expect(c.error, isNotNull);
    c.dispose();
    repo.gate!.complete(const SupportSnapshot());
  });
  test('Milestones derive without duplicate writes', () {
    final data = SupportSnapshot(
      cycles: [cycleFixture()],
      days: {
        'cycle-1': {1: fullDay(1), 2: fullDay(2), 3: fullDay(3)},
      },
      assessments: [
        AssessmentService().score(
          'baseline',
          List.filled(10, 1),
          DateTime(2026),
        ),
      ],
    );
    final milestones = ProgressService().milestones(data, DateTime(2026, 4));
    expect(
      milestones,
      containsAll(['10 Exercises Done', 'First Assessment Complete']),
    );
    expect(milestones.length, 2);
  });
  test('Reminders are opt-in, only incomplete eligible days, never unconfirmed cached data', () {
    final c = cycleFixture(), now = c.dayDate(1);
    expect(
      SupportNotifications.needsReminder(SupportSnapshot(cycles: [c]), now),
      false,
    );
    expect(
      SupportNotifications.needsReminder(
        SupportSnapshot(
          cycles: [c],
          preferences: const NotificationPreferences(daily: true),
        ),
        now,
      ),
      true,
    );
    expect(
      SupportNotifications.needsReminder(
        SupportSnapshot(
          cycles: [c],
          preferences: const NotificationPreferences(daily: true),
          days: {
            c.cycleId: {1: fullDay(1)},
          },
        ),
        now,
      ),
      false,
    );
    expect(
      SupportNotifications.needsReminder(
        SupportSnapshot(
          cycles: [c],
          preferences: const NotificationPreferences(daily: true),
          fromCache: true,
        ),
        now,
      ),
      false,
    );
    expect(
      SupportNotifications.needsReminder(
        SupportSnapshot(
          cycles: [c],
          preferences: const NotificationPreferences(daily: true),
        ),
        c.dayDate(16),
      ),
      false,
    );
  });
  test('Report model excludes internal IDs and includes disclaimer; PDF bytes are generated locally', () async {
    final report = CareReport(
      childName: 'Test child',
      screenings: [],
      support: const SupportSnapshot(),
      createdAt: DateTime(2026),
    );
    expect(report.lines, contains(AppStrings.disclaimer));
    expect(report.lines.join(), isNot(contains('parentId')));
    final bytes = await ReportService().generate(report);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });
  test('Manual referral fallback URL encodes area and specialty and needs no API key', () {
    expect(ProxyPlacesService().configured, false);
    final uri = ReferralLinks.manual('Chicago & suburbs', 'Psychiatrist');
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['query'], 'Psychiatrist Chicago & suburbs');
  });
}
