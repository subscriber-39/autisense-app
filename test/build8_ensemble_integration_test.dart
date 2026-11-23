import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/ai/classifiers/ensemble_questionnaire_classifier.dart';
import 'package:autism_care_app/ai/classifiers/screening_classifier.dart';
import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/ai/models/domain_models.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';
import 'package:autism_care_app/ai/models/ai_errors.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/ai/services/ml_result_controller.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/project_screening_rubric.dart';
import 'package:autism_care_app/support/services/report_service.dart';
import 'package:autism_care_app/support/models/support_models.dart';

import 'fakes.dart';
import 'build7_ml_test.dart'
    show newMLSession, fixtureDomainResult, BrokenBundle;
import 'result_report_refinement_test.dart' show forbiddenReportTerms;

ScreeningSession ensembleFixture(List<int> scores) =>
    newMLSession(scores)
        .copyWith(classifierVersion: EnsembleModels.sessionMethod);

// Synthetic classification is restricted to these unit tests. Native tests
// exercise all real source rows and the actual application classifier.
MLScreeningResult ensembleResult(
  ScreeningSession s, {
  ScreeningDomain? severe,
}) => MLScreeningResult.domainResult(
  resultMethod: EnsembleModels.resultMethod,
  sessionId: s.sessionId,
  childId: s.childId,
  parentId: s.parentId,
  createdAt: DateTime(2026),
  domains: {
    for (final d in ScreeningDomain.values)
      d: DomainPrediction(
        domain: d,
        riskScore: ProjectScreeningRubric.score(s).scores[d]!,
        predictedClass: d == severe ? 'Severe' : 'Low',
        modelArtifactHash: EnsembleModels.hashes[d]!,
      ),
  },
);

class CountingFixture implements ScreeningClassifier {
  int calls = 0;
  bool wrongMethod = false;
  ScreeningDomain? severe;
  @override
  Future<MLScreeningResult> classify(ScreeningSession s) async {
    calls++;
    return wrongMethod
        ? fixtureDomainResult(s)
        : ensembleResult(s, severe: severe);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('New sessions use ensemble; 39 cannot infer, 40 retains separate display score', () async {
    final store = FakeFirestoreService();
    final state = await signedInState(store: store);
    await state.addChild(testChild());
    await flush();
    final draft = await state.startScreening();
    expect(draft.classifierVersion, EnsembleModels.sessionMethod);
    for (var i = 0; i < 39; i++) {
      await state.answer(draft.sessionId, true);
    }
    expect(
      () => EnsembleModels.features(state.sessionById(draft.sessionId)!),
      throwsA(isA<ModelConfigurationException>()),
    );
    await state.answer(draft.sessionId, true);
    final complete = state.sessionById(draft.sessionId)!;
    final raw = EnsembleModels.features(complete);
    for (final d in ScreeningDomain.values) {
      expect(raw[d], List.filled(10, 1.0));
    }
    expect(ProjectScreeningRubric.score(complete).scores.values, [1, 3, 3, 5]);
    state.dispose();
  });
  test('New and Build 7 results roundtrip without relabeling or probability output', () {
    final s = ensembleFixture([0, 3, 6, 8]);
    final result = ensembleResult(s);
    final data = result.toMap();
    expect(data['resultMethod'], 'questionnaire_ensemble');
    expect(MLScreeningResult.fromMap(data).toMap(), data);
    final old = fixtureDomainResult(newMLSession([0, 3, 6, 8]));
    final before = old.toMap();
    expect(MLScreeningResult.fromMap(before).toMap(), before);
    expect(old.resultMethod, DomainModels.resultMethod);
    expect(
      jsonEncode(data, toEncodable: (_) => 'date'),
      isNot(contains('confidence')),
    );
    final invalid = {
      ...data,
      'domains': {
        ...data['domains'],
        'social': {
          ...data['domains']['social'],
          'modelArtifactHash': DomainModels.hashes[ScreeningDomain.social],
        },
      },
    };
    expect(
      () => MLScreeningResult.fromMap(invalid),
      throwsA(isA<ModelConfigurationException>()),
    );
  });
  test('Persisted reload for both methods avoids classification; duplicate run does not duplicate result', () async {
    final s = ensembleFixture([0, 0, 0, 0]);
    final store = FakeFirestoreService();
    final classifier = CountingFixture();
    final inference = AIInferenceService(classifier: classifier);
    final first = MLResultController(
      session: s,
      store: store,
      inference: inference,
      isAuthorized: () => true,
    );
    await Future.wait([first.run(), first.run()]);
    expect(first.status, MLResultStatus.ready);
    expect(classifier.calls, 1);
    final restarted = MLResultController(
      session: s,
      store: store,
      inference: inference,
      isAuthorized: () => true,
    );
    await restarted.run();
    expect(restarted.status, MLResultStatus.ready);
    expect(classifier.calls, 1);
    expect(store.mlResults.length, 1);
    final old = ScreeningSession.fromMap({
      ...newMLSession([0, 3, 6, 8]).toMap(),
      'sessionId': 'historical-build7',
    });
    await store.saveMLResult(fixtureDomainResult(old));
    final history = MLResultController(
      session: old,
      store: store,
      inference: inference,
      isAuthorized: () => true,
    );
    await history.run();
    expect(history.status, MLResultStatus.ready);
    expect(classifier.calls, 1);
    first.dispose();
    restarted.dispose();
    history.dispose();
  });
  test(
    'Wrong provenance is rejected before saving; no standalone fallback',
    () async {
      final s = ensembleFixture([0, 3, 6, 8]);
      final store = FakeFirestoreService();
      final classifier = CountingFixture()..wrongMethod = true;
      final c = MLResultController(
        session: s,
        store: store,
        inference: AIInferenceService(classifier: classifier),
        isAuthorized: () => true,
      );
      await c.run();
      expect(c.status, MLResultStatus.failed);
      expect(store.mlResults, isEmpty);
      expect(c.result, isNull);
      c.dispose();
      await expectLater(
        AIInferenceService().classify(newMLSession([0, 3, 6, 8])),
        throwsA(isA<ModelNotFoundException>()),
      );
    },
  );
  for (final domain in ScreeningDomain.values) {
    test(
      'Independent $domain Severe survives low display scores and clean PDF',
      () {
        final s = ensembleFixture([0, 0, 0, 0]);
        final r = ensembleResult(s, severe: domain);
        expect(r.referralRecommended, true);
        final report = CareReport(
          childName: 'Sample',
          screenings: [s],
          results: [r],
          support: const SupportSnapshot(),
          createdAt: DateTime(2026),
        );
        expect(report.lines, contains(CareReport.referralGuidance));
        expect(report.lines.where((s) => s == 'Result: Severe').length, 1);
        for (final term in forbiddenReportTerms) {
          expect(report.lines.join(' ').toLowerCase(), isNot(contains(term)));
        }
      },
    );
  }
  for (final (label, bundle, matcher) in [
    ('missing', BrokenBundle(), isA<ModelNotFoundException>()),
    ('corrupt', BrokenBundle(corrupt: true), isA<ModelInferenceException>()),
    ('timeout', BrokenBundle(hang: true), isA<TimeoutException>()),
  ]) {
    test(
      'Ensemble $label fails closed without fallback or changing answers',
      () async {
        final s = ensembleFixture([0, 3, 6, 8]);
        final before = s.toMap();
        await expectLater(
          EnsembleQuestionnaireClassifier(
            bundle: bundle,
            timeout: const Duration(seconds: 2),
          ).classify(s),
          throwsA(matcher),
        );
        expect(s.toMap(), before);
      },
    );
  }
  test('Vector contract cannot append risk_score or reorder features', () {
    final data = jsonDecode(
      File('assets/models/ensemble/validation_vectors.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    validateEnsembleVectorMetadata(data);
    expect(
      () => validateEnsembleVectorMetadata({
        ...data,
        'featureOrder': [...data['featureOrder'], 'risk_score'],
      }),
      throwsA(isA<ModelConfigurationException>()),
    );
    expect(
      () => validateEnsembleVectorMetadata({
        ...data,
        'featureOrder': (data['featureOrder'] as List).reversed.toList(),
      }),
      throwsA(isA<ModelConfigurationException>()),
    );
  });
}
