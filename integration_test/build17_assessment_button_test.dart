import 'dart:io';

import 'package:autism_care_app/services/firestore_service.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/screens/personalized_routine_screen.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/fakes.dart';
import '../test/personalized_fixture.dart';
import '../test/phase_five_test.dart' show host;

class _LegacyGrantDeniedStore extends FakeFirestoreService
    implements AssessmentEligibilityReader {
  @override
  Future<bool> canOpenAssessment(ScreeningSession session) async =>
      !session.sessionId.startsWith('postcycle~');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Completed legacy Day 15 opens, submits and restores one full assessment',
    (tester) async {
      final directory = await Directory.systemTemp.createTemp(
        'autisense-build17-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final routines = PersonalizedRoutineStore(
        directory: () async => directory,
      );
      const owner = 'parent-a/child-a';
      final baseline = personalizedFixture(
        parent: 'parent-a',
        child: 'child-a',
        flags: {'motor_07'},
      );
      final backend = _LegacyGrantDeniedStore()
        ..children[owner] = testChild()
        ..sessions[baseline.sessionId] = baseline;
      var app = await signedInState(store: backend);
      var routine = await routines.start(
        owner,
        baseline,
        await ClientActivityCatalog.load(),
        DateTime(2026, 11, 16),
      );
      for (var day = 1; day <= 15; day++) {
        final date = DateTime(2026, 11, 15 + day);
        await routines.record(
          owner,
          routine.id,
          day,
          routine.activities(day).single,
          status: 'Participated',
          comfort: 'Comfortable',
          notes: '',
          now: date,
        );
        routine = await routines.finish(owner, routine.id, day, date);
      }

      await tester.pumpWidget(
        AppScope(
          state: app,
          child: host(
            PersonalizedRoutineScreen(
              owner: owner,
              routine: routine,
              store: routines,
              clock: () => DateTime(2026, 11, 30),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final open = find.text('Open full 40-question assessment');
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 40'), findsOneWidget);

      for (var question = 1; question <= 40; question++) {
        expect(find.text('Question $question of 40'), findsOneWidget);
        await tester.ensureVisible(find.text('Yes'));
        await tester.tap(find.text('Yes'));
        await tester.pumpAndSettle();
      }
      final deadline = DateTime.now().add(const Duration(seconds: 35));
      while (backend.mlResults.isEmpty && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(backend.mlResults, hasLength(1));
      expect(
        await app.countCycleAssessments(
          'parent-a',
          'child-a',
          app.sessions,
          routineStore: routines,
        ),
        1,
      );
      final writes = backend.sessionWrites;
      expect(
        (await app.startCycleAssessment(routine, routines)).sessionId,
        routine.assessmentSessionId,
      );
      expect(backend.sessionWrites, writes);

      app.dispose();
      app = await signedInState(store: backend);
      expect(
        await app.countCycleAssessments(
          'parent-a',
          'child-a',
          app.sessions,
          routineStore: routines,
        ),
        1,
      );
      app.dispose();
      await tester.pumpWidget(const SizedBox());
    },
  );
}
