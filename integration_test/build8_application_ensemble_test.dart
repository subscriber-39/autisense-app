// Real rebuilt ensemble; isolated account/store, no Firebase writes.
// Always run with --no-uninstall. No real child or Firebase data is touched.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/ai/classifiers/ensemble_questionnaire_classifier.dart';
import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';
import 'package:autism_care_app/ai/classifiers/screening_classifier.dart';

import '../test/build7_ml_test.dart' show newMLSession, fixtureDomainResult;
import '../test/result_report_refinement_test.dart' show forbiddenReportTerms;

import 'package:autism_care_app/ai/services/ml_result_controller.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/screens/screening/questionnaire_screen.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import '../test/fakes.dart';
import '../test/client_reconciliation_test.dart' show rubricFixture;
import '../test/phase_five_test.dart' show host;

class CountingEnsemble implements ScreeningClassifier {
  int calls = 0;
  @override
  Future<MLScreeningResult> classify(ScreeningSession session) {
    calls++;
    return EnsembleQuestionnaireClassifier().classify(session);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final domain in ScreeningDomain.values) {
    testWidgets(
      'Ensemble ${domain.name} Severe: new 40 answers, restart reload, history, bars and PDF',
      (tester) async {
        final store = FakeFirestoreService();
        final classifier = CountingEnsemble();
        final state = AppState(
          authService: FakeAuthService(current: parent),
          store: store,
          aiInference: AIInferenceService(classifier: classifier),
        );
        state.start();
        await flush();
        await state.addChild(testChild());
        await flush();
        final old = rubricFixture([0, 3, 6, 0]);
        store.sessions['old'] = old;
        final oldData = old.toMap();
        final draft = await state.startScreening();
        expect(draft.classifierVersion, EnsembleModels.sessionMethod);
        final vectors = jsonDecode(
          await rootBundle.loadString(
            'assets/models/ensemble/validation_vectors.json',
          ),
        ) as Map;
        final answers = <bool>[
          for (final d in ScreeningDomain.values)
            for (final raw
                in vectors['domains'][d.name][d == domain ? 3 : 0]['q'] as List)
              raw == 1,
        ];
        for (var i = 0; i < 39; i++) {
          await state.answer(draft.sessionId, answers[i]);
        }
        expect(state.sessionById(draft.sessionId)!.isComplete, false);
        expect(store.mlResults, isEmpty);
        await state.answer(draft.sessionId, answers.last);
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
        expect(result.toMap()['resultMethod'], EnsembleModels.resultMethod);
        for (final entry in result.domains.entries) {
          expect(
            entry.value.modelArtifactHash,
            EnsembleModels.hashes[entry.key],
          );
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
        expect(classifier.calls, 1);
        final historical = newMLSession([0, 0, 0, 8]);
        final historicalResult = fixtureDomainResult(historical);
        final historicalBefore = historicalResult.toMap();
        await store.saveMLResult(historicalResult);
        final historyController = MLResultController(
          session: historical,
          store: store,
          inference: state.aiInference,
          isAuthorized: () => true,
        );
        await historyController.run();
        expect(historyController.status, MLResultStatus.ready);
        expect(historyController.result!.toMap(), historicalBefore);
        expect(
          classifier.calls,
          1,
          reason: 'No reinference for either saved contract',
        );
        expect(find.byType(LinearProgressIndicator), findsNWidgets(4));
        for (final term in forbiddenReportTerms) {
          expect(report.lines.join(' ').toLowerCase(), isNot(contains(term)));
        }
        historyController.dispose();
        await expectLater(
          EnsembleQuestionnaireClassifier().classify(old),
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
