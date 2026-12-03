import 'dart:io';

import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/screens/screening/ml_result_screen.dart';
import 'package:autism_care_app/services/screening_service.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/routine_time_authority.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/build8_ensemble_integration_test.dart' show ensembleResult;
import '../test/fakes.dart';
import '../test/personalized_fixture.dart';
import '../test/phase_five_test.dart' show host;

class _Authority implements RoutineTimeAuthority {
  DateTime now = DateTime.utc(2026, 1, 1, 12);
  final anchors = <String, RoutineTimeAnchor>{};
  final receipts = <String, Set<int>>{};

  @override
  Future<RoutineTimeAnchor> anchor(
    String owner,
    String key,
    int firstDay, {
    ({String cycleId, String baselineSessionId})? binding,
  }) async => anchors.putIfAbsent(
    key,
    () => RoutineTimeAnchor(now, firstDay, 0, 'UTC'),
  );

  @override
  Future<DateTime> finalize(
    String owner,
    String key,
    int day,
    DateTime civilOpening,
  ) async {
    final saved = receipts.putIfAbsent(key, () => <int>{});
    if (day > 1 && !saved.contains(day - 1)) {
      throw RoutineIneligibleFailure(
        day,
        routineDate(civilOpening),
        previousDay: day - 1,
      );
    }
    saved.add(day);
    return now;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Assessment View Progress opens 40 comparisons and starts Routine 2',
    (tester) async {
      final directory = await Directory.systemTemp.createTemp('build19-nav-');
      addTearDown(() => directory.delete(recursive: true));
      const owner = 'parent-a/child-a';
      final authority = _Authority();
      final routines = PersonalizedRoutineStore(
        directory: () async => directory,
        timeAuthority: authority,
      );
      final initial = personalizedFixture(
        parent: 'parent-a',
        child: 'child-a',
        id: 'initial',
        flags: {'motor_02'},
      );
      var routine = await routines.start(
        owner,
        initial,
        await ClientActivityCatalog.load(),
        authority.now,
      );
      final anchor = authority.anchors[routine.timingKey]!;
      for (var day = 1; day <= 15; day++) {
        authority.now = anchor.startCivilDate.add(
          Duration(days: day - 1, hours: 12),
        );
        for (final activity in routine.activities(day)) {
          await routines.record(
            owner,
            routine.id,
            day,
            activity,
            status: 'Participated',
            comfort: 'Comfortable',
            notes: '',
            now: authority.now,
          );
        }
        routine = await routines.finish(owner, routine.id, day, authority.now);
      }
      final assessment = personalizedFixture(
        parent: 'parent-a',
        child: 'child-a',
        id: routine.assessmentSessionId,
        flags: {'motor_02'},
        completed: authority.now,
      ).copyWith(classifierVersion: EnsembleModels.sessionMethod);
      final backend = FakeFirestoreService()
        ..children[owner] = testChild()
        ..sessions[initial.sessionId] = initial
        ..sessions[assessment.sessionId] = assessment;
      await backend.saveMLResult(ensembleResult(initial));
      await backend.saveMLResult(ensembleResult(assessment));
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: backend,
        screeningService: ScreeningService(allowDevelopmentScoring: true),
        personalizedRoutines: routines,
      )..start();
      await flush();

      await tester.pumpWidget(
        AppScope(
          state: state,
          child: host(
            MLResultScreen(session: assessment, childName: 'Child A'),
          ),
        ),
      );
      final viewProgress = find.text('View Progress');
      for (var i = 0; i < 100 && viewProgress.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.ensureVisible(viewProgress);
      await tester.tap(viewProgress);
      final title = find.text('Screening progress comparison');
      for (var i = 0; i < 100 && title.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(title, findsOneWidget);
      final assessmentCount = find.textContaining('Completed assessments: 1');
      for (var i = 0; i < 100 && assessmentCount.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(assessmentCount, findsOneWidget);
      expect(find.textContaining('Q1:'), findsWidgets);
      expect(find.textContaining('Q40:'), findsOneWidget);
      expect(find.textContaining(' -> Latest score'), findsNWidgets(4));
      expect(find.textContaining(' | Current:'), findsNWidgets(40));
      expect(find.textContaining(' - 15 days finalized'), findsOneWidget);
      expect(find.textContaining('â'), findsNothing);
      expect(find.textContaining('Ã'), findsNothing);

      final next = find.text('Start Next 15-Day Routine');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Routine'));
      for (
        var i = 0;
        i < 100 && find.text('Day 1 of 15').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Day 1 of 15'), findsOneWidget);
      expect(await routines.load(owner), hasLength(2));

      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
}
