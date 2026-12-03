import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/support/services/assessment_service.dart';
import 'package:autism_care_app/support/services/reviewed_content_service.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/support/widgets/support_scope.dart';
import 'package:autism_care_app/support/screens/assessment_screen.dart';
import 'package:autism_care_app/support/screens/exercise_screen.dart';
import 'package:autism_care_app/screens/progress/progress_screen.dart';
import 'package:autism_care_app/state/app_state.dart';

import 'fakes.dart';
import 'phase_four_test.dart' show MemorySupportRepository, cycleFixture;

class AssessmentRepository extends MemorySupportRepository {
  @override
  Future<void> assess(InterventionCycle c, BehavioralAssessment a) async {
    if (snapshot.assessments.any((old) => old.cycleId == a.cycleId)) return;
    writes++;
    snapshot = SupportSnapshot(
      cycles: snapshot.cycles,
      days: snapshot.days,
      assessments: [
        ...snapshot.assessments,
        BehavioralAssessment.fromMap(a.toMap()),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final debug in [false, true]) {
    for (final mode in ['client-review', 'production']) {
      test(
        '$mode blocks example thresholds even with opt-in (debug=$debug)',
        () async {
          final policy = await AssessmentOutcomeClassifier.load(
            environment: AssessmentPolicyEnvironment(
              debugBuild: debug,
              mode: mode,
              allowExamples: true,
            ),
          );
          expect(policy.configured, false);
          for (final delta in [-100.0, 0.0, 5.0, 15.0, 200.0]) {
            expect(policy.classify(delta), isNull);
            expect(
              SamePhaseProgression().nextPhase(1, policy.classify(delta)),
              isNull,
            );
          }
        },
      );
    }
  }
  test('Development mode still needs opt-in and a debug build', () async {
    for (final environment in [
      const AssessmentPolicyEnvironment(debugBuild: true, mode: 'development'),
      const AssessmentPolicyEnvironment(
        debugBuild: false,
        mode: 'development',
        allowExamples: true,
      ),
    ]) {
      expect(
        (await AssessmentOutcomeClassifier.load(environment: environment))
            .configured,
        false,
      );
    }
    final example = await AssessmentOutcomeClassifier.load(
      environment: const AssessmentPolicyEnvironment(
        debugBuild: true,
        mode: 'development',
        allowExamples: true,
      ),
    );
    expect(example.version, 'development-assumption-v1');
    expect(example.classify(15), AssessmentOutcome.improved);
    expect(example.classify(5), AssessmentOutcome.stable);
    expect(example.classify(4.999), AssessmentOutcome.noImprovement);
    expect(SamePhaseProgression().nextPhase(2, example.classify(15)), 2);
  });
  test('Bundled policy defaults off and development metadata cannot claim approval', () async {
    expect((await AssessmentOutcomeClassifier.load()).configured, false);
    expect(
      AssessmentOutcomeClassifier.fromPolicyDocument({
        'enabled': true,
        'approvalStatus': 'approved',
        'version': 'development-assumption-v1',
        'improvedMinPercent': 15,
        'stableMinPercent': 5,
      }).configured,
      false,
    );
  });
  testWidgets(
    'Reviewed reflection saves with pending outcome and never advances cycle',
    (tester) async {
      final cycle = cycleFixture(zone: 'UTC');
      final repo = AssessmentRepository()
        ..snapshot = SupportSnapshot(cycles: [cycle]);
      final controller =
          SupportController(repository: repo, parentId: 'p', childId: 'c')
            ..data = repo.snapshot
            ..content = const ReviewedContent(
              assessmentVersion: 'reviewed-test-fixture',
            );
      await tester.pumpWidget(
        MaterialApp(
          home: SupportScope(
            controller: controller,
            child: AssessmentScreen(cycle: cycle),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        final answer = find.widgetWithText(ChoiceChip, 'Often').at(i);
        await tester.ensureVisible(answer);
        await tester.tap(answer);
        await tester.pump();
      }
      await tester.ensureVisible(find.text('Save reflection'));
      await tester.tap(find.text('Save reflection'));
      await tester.runAsync(() async {
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (controller.busy && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(controller.busy, false);
      expect(repo.writes, 1);
      expect(repo.snapshot.assessments.single.total, 20);
      expect(repo.snapshot.assessments.single.version, 'reviewed-test-fixture');
      expect(repo.snapshot.cycles.single.phaseLevel, 1);
      expect(repo.snapshot.cycles.single.schedule.length, 15);
      expect(
        find.textContaining('Your score is saved without an outcome label'),
        findsOneWidget,
      );
      expect(find.textContaining('Outcome: Improved'), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: SupportScope(
            controller: controller,
            child: const ExerciseScreen(),
          ),
        ),
      );
      expect(find.text('Start next same-phase demo cycle'), findsNothing);
      expect(repo.snapshot.cycles.length, 1);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
  testWidgets(
    'Historical assessment scores and chart remain readable without classification',
    (tester) async {
      final store = FakeFirestoreService()..children['child-a'] = testChild();
      final app = await signedInState(store: store);
      final records = [
        AssessmentService().score(
          'baseline',
          List.filled(10, 1),
          DateTime(2026, 1),
        ),
        AssessmentService().score(
          'cycle-1',
          List.filled(10, 2),
          DateTime(2026, 2),
        ),
      ];
      final controller = SupportController(
        repository: AssessmentRepository(),
        parentId: 'p',
        childId: 'c',
      )..data = SupportSnapshot(assessments: records);
      await tester.pumpWidget(
        MaterialApp(
          home: AppScope(
            state: app,
            child: SupportScope(
              controller: controller,
              child: const Scaffold(body: ProgressScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Assessment score over time'), findsOneWidget);
      expect(find.text('2026-01-01: 10/30 (development-v1)'), findsOneWidget);
      expect(find.text('2026-02-01: 20/30 (development-v1)'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              w.painter.runtimeType.toString() == '_ScoreChart',
        ),
        findsOneWidget,
      );
      expect(
        controller.policy.classify(controller.comparison?.percent),
        isNull,
      );
      expect(find.text('Milestones'), findsNothing);
      expect(find.text('10 Exercises Done'), findsNothing);
      expect(
        find.text(
          'Your milestones will appear as activity records accumulate.',
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      app.dispose();
    },
  );
}
