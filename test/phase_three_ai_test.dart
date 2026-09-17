import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/ai/app_ai_config.dart';
import 'package:autism_care_app/ai/classifiers/screening_classifier.dart';
import 'package:autism_care_app/ai/classifiers/tflite_screening_classifier.dart';
import 'package:autism_care_app/ai/models/ai_errors.dart';
import 'package:autism_care_app/ai/models/ai_model_metadata.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';
import 'package:autism_care_app/ai/preprocessing/questionnaire_preprocessor.dart';
import 'package:autism_care_app/ai/services/model_loader.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/ai/services/ml_result_controller.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/screening_service.dart' as legacy;

import 'fakes.dart';
import 'screening_service_test.dart' show answers;

ScreeningSession completeSession() => ScreeningSession(
  sessionId: 's',
  childId: 'child-a',
  parentId: 'parent-a',
  startedAt: DateTime(2026),
  completedAt: DateTime(2026),
  isComplete: true,
  currentQuestionIndex: 39,
  answers: answers(8),
  classifierVersion: 'unscored-v1',
);

Map<String, dynamic> metadataFixture() => {
  'enabled': true,
  'modelName': 'Synthetic metadata fixture',
  'version': 'test-v1',
  'metadataVersion': 'test-v1',
  'questionnaireVersion': ScreeningQuestions.version,
  'inputShape': [1, 40],
  'outputShape': [1, 4],
  'inputType': 'float32',
  'outputType': 'float32',
  'featureOrder': List.generate(40, (i) => 40 - i),
  'questionTexts': ScreeningQuestions.all.reversed.map((q) => q.text).toList(),
  'yesValue': 2.0,
  'noValue': -3.0,
  'outputLabels': severityLabels,
  'outputInterpretation': 'probabilities',
  'decisionRule': 'unique-argmax',
  'validationVectors': [
    {
      'input': List.filled(40, 2.0),
      'output': [0.1, 0.6, 0.2, 0.1],
      'expectedClass': 'Mild',
      'tolerance': 0.0001,
    },
  ],
};
MLScreeningResult resultFixture() => MLScreeningResult(
  sessionId: 's',
  childId: 'child-a',
  parentId: 'parent-a',
  modelName: 'Synthetic test double',
  modelVersion: 'test-v1',
  predictedSeverity: 'Mild',
  createdAt: DateTime(2026),
  isDevelopmentResult: false,
  questionnaireVersion: ScreeningQuestions.version,
  metadataVersion: 'test-v1',
  confidenceScore: 0.7,
  confidenceInterpretation: 'model-probability-not-calibrated',
);

class StubClassifier implements ScreeningClassifier {
  StubClassifier({this.failure, this.gate});
  Object? failure;
  Completer<MLScreeningResult>? gate;
  int calls = 0;
  @override
  Future<MLScreeningResult> classify(ScreeningSession session) async {
    calls++;
    if (gate != null) return gate!.future;
    if (failure != null) throw failure!;
    return resultFixture();
  }
}

class MemoryBundle extends CachingAssetBundle {
  MemoryBundle(this.files);
  final Map<String, String> files;
  @override
  Future<ByteData> load(String key) async {
    final value = files[key];
    if (value == null) throw StateError('Missing asset');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
  }
}

class FailingResultStore extends FakeFirestoreService {
  bool fail = true;
  @override
  Future<void> saveMLResult(MLScreeningResult result) async {
    if (fail) throw StateError('Offline');
    await super.saveMLResult(result);
  }
}

void main() {
  test('Enabled model metadata requires bounded validation vectors', () {
    expect(
      () => AIModelMetadata.fromMap(
        {...metadataFixture()}..remove('validationVectors'),
      ),
      throwsA(isA<ModelConfigurationException>()),
    );
    expect(
      () => AIModelMetadata.fromMap({
        ...metadataFixture(),
        'validationVectors': [],
      }),
      throwsA(isA<ModelConfigurationException>()),
    );
    expect(
      () => AIModelMetadata.fromMap({
        ...metadataFixture(),
        'validationVectors': [
          {
            'input': List.filled(40, 2.0),
            'output': [.1, .6, .2, .1],
            'tolerance': .5,
          },
        ],
      }),
      throwsA(isA<ModelConfigurationException>()),
    );
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Default completion saves all answers without generating a development score', () {
    final service = legacy.ScreeningService();
    var session = ScreeningSession(
      sessionId: 's',
      childId: 'c',
      parentId: 'p',
      startedAt: DateTime(2026),
    );
    for (var i = 0; i < 40; i++) {
      session = service.answer(session, true);
    }
    expect(session.isComplete, true);
    expect(session.answers.length, 40);
    expect(session.classifierVersion, 'unscored-v1');
    expect(session.totalScore, isNull);
    expect(session.provisionalSeverity, isNull);
    expect(ScreeningSession.fromMap(session.toMap()).isComplete, true);
  });
  test(
    'Current questionnaire never uses obsolete development ML fallback',
    () async {
      final missing = StubClassifier(failure: const ModelNotFoundException());
      await expectLater(
        AIInferenceService(classifier: missing).classify(completeSession()),
        throwsA(isA<ModelNotFoundException>()),
      );
      await expectLater(
        AIInferenceService(
          config: const AppAIConfig(allowDevelopmentMLFallback: true),
          classifier: missing,
        ).classify(completeSession()),
        throwsA(isA<ModelNotFoundException>()),
      );
    },
  );
  test('Valid classifier takes precedence over explicitly enabled development fallback', () async {
    final result = await AIInferenceService(
      config: const AppAIConfig(allowDevelopmentMLFallback: true),
      classifier: StubClassifier(),
    ).classify(completeSession());
    expect(result.isDevelopmentResult, false);
  });
  test(
    'Bad model metadata never silently falls back to development scoring',
    () async {
      await expectLater(
        AIInferenceService(
          config: const AppAIConfig(allowDevelopmentMLFallback: true),
          classifier: StubClassifier(
            failure: const ModelConfigurationException(),
          ),
        ).classify(completeSession()),
        throwsA(isA<ModelConfigurationException>()),
      );
    },
  );
  test('Questionnaire preprocessing respects explicit feature order and Yes/No encoding', () {
    final input = QuestionnairePreprocessor().prepare(
      completeSession(),
      AIModelMetadata.fromMap(metadataFixture()),
    );
    expect(input.length, 1);
    expect(input.single.length, 40);
    expect(input.single.take(32), everyElement(-3.0));
    expect(input.single.skip(32), everyElement(2.0));
  });
  test('Metadata rejects absent encoding, guessed shapes, labels, and question mismatch', () {
    for (final change in [
      <String, dynamic>{'yesValue': null},
      {'featureOrder': List.filled(40, 1)},
      {
        'inputShape': [40],
      },
      {
        'outputLabels': ['a', 'b', 'c', 'd'],
      },
      {'outputInterpretation': 'logits'},
      {'questionTexts': List.filled(40, 'Different question')},
      {'noValue': double.nan},
    ]) {
      expect(
        () => AIModelMetadata.fromMap({...metadataFixture(), ...change}),
        throwsA(isA<ModelConfigurationException>()),
      );
    }
  });
  test('Incomplete or mismatched answers cannot be inferred', () {
    final m = AIModelMetadata.fromMap(metadataFixture());
    expect(
      () => QuestionnairePreprocessor().prepare(
        completeSession().copyWith(answers: answers(8).take(39).toList()),
        m,
      ),
      throwsA(isA<ModelConfigurationException>()),
    );
    expect(
      () => QuestionnairePreprocessor().prepare(
        completeSession().copyWith(isComplete: false),
        m,
      ),
      throwsA(isA<ModelConfigurationException>()),
    );
  });
  test(
    'Missing and disabled model assets are controlled unavailable states',
    () async {
      await expectLater(
        ModelLoader(bundle: MemoryBundle({})).load(const AppAIConfig()),
        throwsA(isA<ModelNotFoundException>()),
      );
      await expectLater(
        ModelLoader().load(const AppAIConfig()),
        throwsA(isA<ModelNotFoundException>()),
      );
      final bundle = MemoryBundle({
        'assets/models/model_config.json': jsonEncode({
          'questionnaire': metadataFixture(),
        }),
      });
      await expectLater(
        ModelLoader(bundle: bundle).load(const AppAIConfig()),
        throwsA(isA<ModelNotFoundException>()),
      );
    },
  );
  test('Malformed configuration is distinct from a missing model', () async {
    await expectLater(
      ModelLoader(
        bundle: MemoryBundle({'assets/models/model_config.json': 'bad json'}),
      ).load(const AppAIConfig()),
      throwsA(isA<ModelConfigurationException>()),
    );
  });
  test(
    'Output must be a finite probability vector with an unambiguous winner',
    () {
      expect(
        TFLiteScreeningClassifier.validatedPrediction([0.1, 0.2, 0.6, 0.1]),
        2,
      );
      for (final values in [
        [0.5, 0.5, 0.0, 0.0],
        [double.nan, 0.0, 0.0, 1.0],
        [-1.0, 1.0, 0.0, 1.0],
        [1.0],
        [0.1, 0.1, 0.1, 0.1],
      ]) {
        expect(
          () => TFLiteScreeningClassifier.validatedPrediction(values),
          throwsA(isA<ModelInferenceException>()),
        );
      }
    },
  );
  test('ML result round trip preserves ownership, confidence, versions, timestamp, and no image data', () {
    final result = resultFixture(),
        restored = MLScreeningResult.fromMap(resultFixture().toMap());
    expect(restored.toMap(), result.toMap());
    expect(
      restored.toMap().keys.any((k) => k.toLowerCase().contains('image')),
      false,
    );
  });
  test(
    'Concurrent inference requests share one classifier operation',
    () async {
      final gate = Completer<MLScreeningResult>(),
          classifier = StubClassifier(gate: Completer<MLScreeningResult>());
      classifier.gate = gate;
      final service = AIInferenceService(classifier: classifier);
      final first = service.classify(completeSession()),
          second = service.classify(completeSession());
      expect(classifier.calls, 1);
      gate.complete(resultFixture());
      expect(await first, same(await second));
    },
  );
  test(
    'Controller loads persisted results without running another inference',
    () async {
      final store = FakeFirestoreService(), classifier = StubClassifier();
      await store.saveMLResult(resultFixture());
      final controller = MLResultController(
        session: completeSession(),
        store: store,
        inference: AIInferenceService(classifier: classifier),
        isAuthorized: () => true,
      );
      await controller.run();
      expect(controller.status, MLResultStatus.ready);
      expect(classifier.calls, 0);
      controller.dispose();
    },
  );
  test(
    'Save retry preserves result identity and does not rerun inference',
    () async {
      final store = FailingResultStore(), classifier = StubClassifier();
      final controller = MLResultController(
        session: completeSession(),
        store: store,
        inference: AIInferenceService(classifier: classifier),
        isAuthorized: () => true,
      );
      await controller.run();
      expect(controller.status, MLResultStatus.failed);
      final first = controller.result;
      store.fail = false;
      await controller.run();
      expect(controller.status, MLResultStatus.ready);
      expect(controller.result, same(first));
      expect(classifier.calls, 1);
      controller.dispose();
    },
  );
  test('Timeout ends loading, coalesces retry, and logout prevents late result persistence', () async {
    final gate = Completer<MLScreeningResult>(),
        store = FakeFirestoreService(),
        classifier = StubClassifier();
    classifier.gate = gate;
    var authorized = true;
    final controller = MLResultController(
      session: completeSession(),
      store: store,
      inference: AIInferenceService(classifier: classifier),
      isAuthorized: () => authorized,
      timeout: const Duration(milliseconds: 10),
    );
    await controller.run();
    expect(controller.status, MLResultStatus.failed);
    expect(controller.busy, false);
    final retry = controller.run();
    await flush();
    expect(classifier.calls, 1);
    authorized = false;
    gate.complete(resultFixture());
    await retry;
    expect(store.mlResults, isEmpty);
    controller.dispose();
  });
  test(
    'Missing model ends in unavailable state and never writes a result',
    () async {
      final store = FakeFirestoreService();
      final controller = MLResultController(
        session: completeSession(),
        store: store,
        inference: AIInferenceService(
          classifier: StubClassifier(failure: const ModelNotFoundException()),
        ),
        isAuthorized: () => true,
      );
      await controller.run();
      expect(controller.status, MLResultStatus.unavailable);
      expect(store.mlResults, isEmpty);
      controller.dispose();
    },
  );
}
