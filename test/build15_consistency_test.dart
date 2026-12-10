import 'dart:io';

import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/screening_dates.dart';
import 'package:autism_care_app/services/firestore_service.dart';
import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/app_open_streak.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/notification_service.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/progress_service.dart';
import 'package:autism_care_app/support/services/report_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import 'personalized_fixture.dart';
import 'fakes.dart';
import 'build8_ensemble_integration_test.dart' show ensembleResult;

class _MissingLegacyGrantStore extends FakeFirestoreService
    implements AssessmentEligibilityReader {
  @override
  Future<bool> canOpenAssessment(ScreeningSession session) async =>
      !session.sessionId.startsWith('postcycle~');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Calendar days use the newest completed full screening for the owner',
    () {
      final now = DateTime(2027, 1, 1, 0, 1);
      final fixture = personalizedFixture(parent: 'p', child: 'a');
      ScreeningSession session(
        String id,
        DateTime? date, {
        String child = 'a',
        bool complete = true,
      }) => ScreeningSession(
        sessionId: id,
        parentId: 'p',
        childId: child,
        startedAt: DateTime(2026, 12, 1),
        completedAt: date,
        isComplete: complete,
        answers: fixture.answers,
      );
      final yesterday = DateTime(2026, 12, 31, 23, 59);
      final today = DateTime(2027, 1, 1);
      final records = [
        session('old', DateTime(2026, 12, 25)),
        session('missing', null),
        session('draft', today, complete: false),
        session('child-b', today, child: 'b'),
        session('future', DateTime(2027, 1, 2)),
        session('latest', yesterday.toUtc()),
      ];
      DateTime? latest(String child) => ScreeningDates.latest(
        records,
        parentId: 'p',
        childId: child,
        now: now,
      );
      expect(latest('a'), yesterday.toUtc());
      expect(ScreeningDates.elapsedDays(latest('a')!, now), 1);
      expect(ScreeningDates.elapsedDays(latest('b')!, now), 0);
      expect(latest('missing-child'), isNull);
      expect(ScreeningDates.elapsedDays(DateTime(2026, 12, 25), now), 7);
      expect(
        ScreeningSession.fromMap({
          ...records.last.toMap(),
          'completedAt': 'invalid',
        }).completedAt,
        isNull,
      );
    },
  );

  test('Only one full saved ensemble assessment counts per finalized cycle after restart', () async {
    final dir = await Directory.systemTemp.createTemp('autisense-cycle-');
    addTearDown(() => dir.delete(recursive: true));
    final routines = PersonalizedRoutineStore(directory: () async => dir);
    const owner = 'parent-a/child-a';
    final baseline = personalizedFixture(
      parent: 'parent-a',
      child: 'child-a',
      flags: {'motor_02'},
    );
    final store = _MissingLegacyGrantStore()
      ..children[owner] = testChild()
      ..sessions[baseline.sessionId] = baseline;
    var state = await signedInState(store: store);
    final start = DateTime(2026, 10, 1);
    final routine = await routines.start(
      owner,
      baseline,
      await ClientActivityCatalog.load(),
      start,
    );
    await expectLater(
      state.startCycleAssessment(routine, routines, now: DateTime(2026, 12, 1)),
      throwsStateError,
    );
    for (var day = 1; day <= 15; day++) {
      final date = DateTime(2026, 10, day);
      await routines.record(
        owner,
        routine.id,
        day,
        routine.activities(day).single,
        status: 'Skipped',
        comfort: 'Comfortable',
        notes: '',
        now: date,
      );
      await routines.finish(owner, routine.id, day, date);
    }
    Future<int> count() => state.countCycleAssessments(
      'parent-a',
      'child-a',
      state.sessions,
      routineStore: routines,
    );
    expect(routine.assessmentSessionId, startsWith('cycleassessment-'));
    expect(
      PersonalizedRoutine.assessmentBaselineId(
        routine.restrictedLegacyAssessmentSessionId,
      ),
      baseline.sessionId,
    );
    final restrictedDraft = ScreeningSession(
      sessionId: routine.restrictedLegacyAssessmentSessionId,
      parentId: 'parent-a',
      childId: 'child-a',
      startedAt: DateTime(2026, 11, 30),
      classifierVersion: EnsembleModels.sessionMethod,
    );
    store.sessions[restrictedDraft.sessionId] = restrictedDraft;
    store.changes.add(null);
    await flush();
    final draft = await state.startCycleAssessment(routine, routines);
    expect(draft.sessionId, routine.assessmentSessionId);
    expect(store.sessions, contains(restrictedDraft.sessionId));
    expect(state.activeSession, isNull);
    for (var i = 0; i < 39; i++) {
      await state.answer(draft.sessionId, true);
    }
    expect(await count(), 0);
    expect(
      (await state.startCycleAssessment(routine, routines)).answers.length,
      39,
    );
    await state.answer(draft.sessionId, true);
    final completed = state.sessionById(draft.sessionId)!;
    expect(completed.answers.length, 40);
    expect(await count(), 0);
    await store.saveMLResult(ensembleResult(completed));
    expect(await count(), 1);
    final writes = store.sessionWrites;
    expect(
      (await state.startCycleAssessment(routine, routines)).sessionId,
      draft.sessionId,
    );
    expect(store.sessionWrites, writes);
    state.dispose();
    state = await signedInState(store: store);
    expect(await count(), 1);
    expect(
      await state.countCycleAssessments(
        'parent-a',
        'child-b',
        state.sessions,
        routineStore: routines,
      ),
      0,
    );
    state.dispose();
  });

  test('Complete dates use all English ordinal exceptions', () {
    expect(ScreeningDates.format(DateTime(2026, 11, 30)), 'Mon 30th Nov 2026');
    for (final item in {
      1: 'st',
      2: 'nd',
      3: 'rd',
      4: 'th',
      11: 'th',
      12: 'th',
      13: 'th',
      21: 'st',
      22: 'nd',
      23: 'rd',
      31: 'st',
    }.entries) {
      expect(
        ScreeningDates.format(DateTime(2026, 12, item.key)),
        contains('${item.key}${item.value} Dec 2026'),
      );
    }
  });

  test(
    'Daily schedule rolls through midnight and preserves local wall time',
    () {
      zones.initializeTimeZones();
      final zone = tz.getLocation('America/Chicago');
      final now = tz.TZDateTime(zone, 2026, 10, 31, 22);
      final next = SupportNotifications.nextDailyTime(now, 8, 15);
      expect((next.month, next.day, next.hour, next.minute), (11, 1, 8, 15));
    },
  );

  test(
    'Build 14 routine storage produces child-specific shared PDF metrics',
    () async {
      final dir = await Directory.systemTemp.createTemp('autisense-build15-');
      addTearDown(() => dir.delete(recursive: true));
      final routines = PersonalizedRoutineStore(directory: () async => dir);
      final streaks = AppOpenStreakStore(directory: () async => dir);
      final baseline = personalizedFixture(
        parent: 'p',
        child: 'a',
        flags: {'motor_02'},
      );
      final day1 = DateTime(2026, 11, 25);
      const support = SupportSnapshot();
      Future<ProgressMetrics> metrics(String child) => ProgressMetrics.read(
        support,
        'p',
        child,
        routines: routines,
        streaks: streaks,
        now: DateTime(2026, 11, 26),
      );
      expect((await metrics('a')).streak, 0);
      final routine = await routines.start(
        'p/a',
        baseline,
        await ClientActivityCatalog.load(),
        day1,
      );
      expect(routine.assessmentEligible(DateTime(2027)), isFalse);
      expect(
        PersonalizedRoutine.assessmentBaselineId(
          routine.restrictedLegacyAssessmentSessionId,
        ),
        baseline.sessionId,
      );
      await streaks.record('p', 'a', day1);
      final day2 = DateTime(2026, 11, 26);
      await streaks.record('p', 'a', day2);
      for (final (number, date) in [(1, day1), (2, day2)]) {
        await routines.record(
          'p/a',
          routine.id,
          number,
          routine.activities(number).single,
          status: 'Participated',
          comfort: 'Comfortable',
          notes: '',
          now: date,
        );
        await routines.finish('p/a', routine.id, number, date);
      }
      final a = await metrics('a');
      final b = await metrics('b');
      expect((a.activities, a.streak), (2, 2));
      expect((b.activities, b.streak), (0, 0));
      final report = CareReport(
        childName: 'Synthetic QA child',
        screenings: [baseline],
        support: support,
        metrics: a,
        createdAt: day2,
      );
      expect(
        report.lines,
        containsAll(['Activities completed: 2', 'Current streak: 2 days']),
      );
      expect(report.lines.join('\n'), isNot(contains('Check-ins completed')));
      final pdf = await ReportService().generate(report);
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      const output = String.fromEnvironment('AUTISENSE_QA_PDF');
      if (output.isNotEmpty) await File(output).writeAsBytes(pdf, flush: true);
    },
  );
}
