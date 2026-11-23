// Real production TFLite classifier; isolated memory account/store only.
// Always run with --no-uninstall. No real child or Firebase data is touched.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/ai/classifiers/domain_questionnaire_classifier.dart';
import 'package:autism_care_app/ai/models/domain_models.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/ai/services/ml_result_controller.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/screens/screening/questionnaire_screen.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import '../test/fakes.dart';
import '../test/client_reconciliation_test.dart' show rubricFixture;
import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final domain in ScreeningDomain.values) {
    testWidgets(
      'Real ${domain.name} Severe: 40 answers, save/reload, referral, PDF',
      (tester) async {
        final store = FakeFirestoreService();
        final state = AppState(
          authService: FakeAuthService(current: parent),
          store: store,
          // Explicit historical contract fixture, never a production fallback.
          aiInference: AIInferenceService(
            classifier: DomainQuestionnaireClassifier(),
          ),
        );
        state.start();
        await flush();
        await state.addChild(testChild());
        await flush();
        final old = rubricFixture([0, 3, 6, 0]);
        store.sessions['old'] = old;
        final oldData = old.toMap();
        await store.saveSession(
          ScreeningSession(
            sessionId: 'existing-build7-draft',
            childId: 'child-a',
            parentId: 'parent-a',
            startedAt: DateTime(2026),
            classifierVersion: DomainModels.sessionMethod,
          ),
        );
        await flush();
        final draft = await state.startScreening();
        expect(draft.classifierVersion, DomainModels.sessionMethod);
        final scores = [0, 0, 0, 0]..[domain.index] = 8;
        final answers = rubricFixture(scores).answers;
        for (var i = 0; i < 39; i++) {
          await state.answer(draft.sessionId, answers[i].response);
        }
        expect(state.sessionById(draft.sessionId)!.isComplete, false);
        expect(store.mlResults, isEmpty);
        await state.answer(draft.sessionId, answers.last.response);
        final session = state.sessionById(draft.sessionId)!;
        expect(session.isComplete, true);
        expect(session.answers.length, 40);
        await tester.pumpWidget(
          host(
            AppScope(
              state: state,
              child: QuestionnaireScreen(
                sessionId: session.sessionId,
                childName: 'QA child',
              ),
            ),
          ),
        );
        final deadline = DateTime.now().add(const Duration(seconds: 35));
        while (store.mlResults.isEmpty && DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        await tester.pumpAndSettle();
        expect(find.text('Referral recommended'), findsOneWidget);
        expect(find.text('View Referral Options'), findsOneWidget);
        expect(find.text('Project screening rubric'), findsNothing);
        final result = store.mlResults.values.single;
        expect(result.domains[domain]!.predictedClass, 'Severe');
        expect(
          result.domains.entries
              .where((e) => e.key != domain)
              .map((e) => e.value.predictedClass),
          everyElement('Low'),
        );
        expect(result.toMap()['resultMethod'], DomainModels.resultMethod);
        for (final entry in result.domains.entries) {
          expect(entry.value.modelArtifactHash, DomainModels.hashes[entry.key]);
        }
        final reloaded = await store.loadMLResult(session);
        expect(reloaded!.toMap(), result.toMap());
        final controller = MLResultController(
          session: session,
          store: store,
          inference: state.aiInference,
          isAuthorized: () => true,
        );
        await controller.run();
        expect(controller.status, MLResultStatus.ready);
        expect(controller.result!.createdAt, result.createdAt);
        expect(store.mlResults.length, 1);
        final report = CareReport(
          childName: 'QA child',
          screenings: [session],
          results: [reloaded],
          support: const SupportSnapshot(),
          createdAt: DateTime.now(),
        );
        expect(report.lines.join('\n'), contains('Screening Summary'));
        final pdf = await ReportService().generate(report);
        expect(pdf.take(4), [37, 80, 68, 70]);
        expect(old.toMap(), oldData);
        await expectLater(
          DomainQuestionnaireClassifier().classify(old),
          throwsException,
        );
        controller.dispose();
        await tester.pumpWidget(const SizedBox());
        state.dispose();
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
