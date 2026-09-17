import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:autism_care_app/ai/classifiers/domain_questionnaire_classifier.dart';
import 'package:autism_care_app/ai/classifiers/screening_classifier.dart';
import 'package:autism_care_app/ai/models/ai_errors.dart';
import 'package:autism_care_app/ai/models/domain_models.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/ai/services/ml_result_controller.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/project_screening_rubric.dart';
import 'package:autism_care_app/screens/screening/ml_result_screen.dart';
import 'package:autism_care_app/screens/screening/screening_screen.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import 'client_reconciliation_test.dart' show rubricFixture;
import 'fakes.dart';
import 'phase_five_test.dart' show host;

ScreeningSession newMLSession(List<int> scores) =>
    rubricFixture(scores)
        .copyWith(classifierVersion: DomainModels.sessionMethod);

// UI/unit double only. Native integration tests use the actual classifier.
class FixtureDomainClassifier implements ScreeningClassifier {
  int calls = 0;
  @override
  Future<MLScreeningResult> classify(ScreeningSession session) async {
    calls++;
    return fixtureDomainResult(session);
  }
}

MLScreeningResult fixtureDomainResult(ScreeningSession session) =>
    MLScreeningResult.domainResult(
      sessionId: session.sessionId,
      childId: session.childId,
      parentId: session.parentId,
      createdAt: DateTime(2026, 9, 15),
      domains: {
        for (final entry in ProjectScreeningRubric.score(
          session,
        ).scores.entries)
          entry.key: DomainPrediction(
            domain: entry.key,
            riskScore: entry.value,
            predictedClass:
                DomainModels.labels[ProjectScreeningRubric.band(entry.value)
                    .index],
            modelArtifactHash: DomainModels.hashes[entry.key]!,
          ),
      },
    );

class BrokenBundle extends CachingAssetBundle {
  BrokenBundle({this.hang = false, this.corrupt = false});
  final bool hang, corrupt;
  @override
  Future<ByteData> load(String key) async {
    if (hang) return Completer<ByteData>().future;
    if (!corrupt) throw FlutterError('Synthetic missing asset');
    return ByteData.sublistView(
      Uint8List.fromList(
        key.endsWith('.json')
            ? File(key).readAsBytesSync()
            : utf8.encode('invalid model'),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Mounted landing refreshes when result saves from another route',
    (tester) async {
      final store = FakeFirestoreService();
      final classifier = FixtureDomainClassifier();
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
        aiInference: AIInferenceService(classifier: classifier),
      );
      state.start();
      await flush();
      await state.addChild(testChild());
      await flush();
      final session = newMLSession([8, 0, 0, 0]);
      await store.saveSession(session);
      await flush();
      await tester.pumpWidget(
        AppScope(
          state: state,
          child: host(
            Column(
              children: [
                const Expanded(child: ScreeningScreen()),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.push<int>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MLResultScreen(
                          session: session,
                          childName: 'QA child',
                        ),
                      ),
                    ),
                    child: const Text('Complete from another route'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Your answers are saved. Open the result to finish analysis.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Complete from another route'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('View Referral Options'));
      await tester.tap(find.text('View Referral Options'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Your answers are saved. Open the result to finish analysis.',
        ),
        findsNothing,
      );
      expect(find.text('Severe'), findsOneWidget);
      expect(find.text('Low'), findsNWidgets(3));
      expect(store.mlResults.length, 1);
      expect(classifier.calls, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  for (final width in [360.0, 390.0, 430.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'Saved ML landing and full result $width, RTL/dark/large=$rtl, Referral callback',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = rtl ? 1.6 : 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final store = FakeFirestoreService();
          final state = await signedInState(store: store);
          await state.addChild(testChild());
          await flush();
          final session = newMLSession([0, 3, 6, 8]);
          await store.saveSession(session);
          await store.saveMLResult(fixtureDomainResult(session));
          await flush();
          int? destination;
          final locale = Locale(rtl ? 'ur' : 'en');
          String tr(String value) => CareLocalizations(locale).text(value);
          await tester.pumpWidget(
            AppScope(
              state: state,
              child: host(
                ScreeningScreen(onNavigate: (value) => destination = value),
                locale: locale,
                dark: rtl,
              ),
            ),
          );
          await tester.pumpAndSettle();
          for (final label in DomainModels.labels) {
            expect(find.text(tr(label)), findsOneWidget);
          }
          expect(find.text('Project screening rubric'), findsNothing);
          final view = find.text(tr('View Full Result'));
          await tester.ensureVisible(view);
          await tester.tap(view);
          await tester.pumpAndSettle();
          final referral = find.text(tr('View Referral Options'));
          await tester.ensureVisible(referral);
          await tester.tap(referral);
          await tester.pumpAndSettle();
          expect(destination, 3);
          expect(tester.takeException(), isNull);
          expect(store.mlResults.length, 1);
          await tester.pumpWidget(const SizedBox());
          state.dispose();
        },
      );
    }
  }
  test('Missing or changed validation metadata fails closed', () {
    final valid = jsonDecode(
      File('assets/models/ml/validation_vectors.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    validateDomainVectorMetadata(valid);
    for (final changed in [
      {
        ...valid,
        'answerEncoding': {'yes': 0, 'no': 1},
      },
      {
        ...valid,
        'featureOrder': ['risk_score'],
      },
      {...valid, 'classIndexOrder': DomainModels.labels.reversed.toList()},
      {...valid, 'domains': <String, dynamic>{}},
      {...valid, 'tolerance': 0.1},
    ]) {
      expect(
        () => validateDomainVectorMetadata(changed),
        throwsA(isA<ModelConfigurationException>()),
      );
    }
  });
  test('Raw Yes/No stays 1/0; only feature 11 uses reverse scoring', () {
    final session = newMLSession([0, 3, 6, 8]);
    final features = DomainModels.features(session);
    for (final domain in ScreeningDomain.values) {
      expect(
        features[domain]!.take(10),
        session.answers
            .where((a) => a.domain == domain)
            .map((a) => a.response ? 1.0 : 0.0),
      );
      expect(features[domain]!.last, [0, 3, 6, 8][domain.index]);
    }
    expect(
      features[ScreeningDomain.social]![8],
      0.0,
    ); // Q9 reverse, raw No remains zero.
  });
  test('Every client vector has raw Q order, declared risk and explicit class/tolerance', () {
    final vectors = jsonDecode(
      File('assets/models/ml/validation_vectors.json').readAsStringSync(),
    ) as Map;
    expect(vectors['answerEncoding'], {'yes': 1, 'no': 0});
    expect(vectors['tolerance'], 1e-5);
    expect(vectors['classIndexOrder'], DomainModels.labels);
    for (final domain in ScreeningDomain.values) {
      for (final vector in (vectors['domains'] as Map)[domain.name] as List) {
        final base = newMLSession([0, 0, 0, 0]);
        final session = base.copyWith(
          answers: [
            for (final a in base.answers)
              a.domain != domain
                  ? a
                  : ScreeningAnswer(
                      questionNumber: a.questionNumber,
                      domain: a.domain,
                      questionText: a.questionText,
                      response: vector['q'][(a.questionNumber - 1) % 10] == 1,
                      answeredAt: a.answeredAt,
                    ),
          ],
        );
        expect(DomainModels.features(session)[domain], [
          ...vector['q'],
          vector['riskScore'],
        ]);
      }
    }
  });
  test(
    'Current ML tensor validation rejects count, shape and dtype changes',
    () {
      for (final size in [10, 15, 40, 60]) {
        expect(
          () => validateDomainTensorContract(
            [
              [1, size],
            ],
            [TensorType.float32],
            [
              [1, 4],
            ],
            [TensorType.float32],
          ),
          throwsA(isA<ModelConfigurationException>()),
        );
      }
      expect(
        () => validateDomainTensorContract(
          [
            [1, 11],
          ],
          [TensorType.int32],
          [
            [1, 4],
          ],
          [TensorType.float32],
        ),
        throwsA(isA<ModelConfigurationException>()),
      );
      expect(
        () => validateDomainTensorContract(
          [
            [1, 11],
          ],
          [TensorType.float32],
          [
            [1, 4],
          ],
          [TensorType.int32],
        ),
        throwsA(isA<ModelConfigurationException>()),
      );
      validateDomainTensorContract(
        [
          [1, 11],
        ],
        [TensorType.float32],
        [
          [1, 4],
        ],
        [TensorType.float32],
      );
    },
  );
  test(
    'Incomplete and historical sessions cannot become current ML results',
    () async {
      final current = newMLSession([0, 0, 0, 0]);
      expect(
        () => DomainModels.features(
          current.copyWith(answers: current.answers.take(39).toList()),
        ),
        throwsStateError,
      );
      final historical = rubricFixture([8, 3, 6, 0]);
      final before = historical.toMap();
      await expectLater(
        DomainQuestionnaireClassifier().classify(historical),
        throwsA(isA<ModelNotFoundException>()),
      );
      expect(historical.toMap(), before);
    },
  );
  for (final (label, bundle, matcher) in [
    ('missing', BrokenBundle(), isA<ModelNotFoundException>()),
    ('corrupt', BrokenBundle(corrupt: true), isA<ModelInferenceException>()),
    ('timeout', BrokenBundle(hang: true), isA<TimeoutException>()),
  ]) {
    test('$label model fails closed and keeps completed answers', () async {
      final session = newMLSession([0, 3, 6, 8]);
      final before = session.toMap();
      await expectLater(
        DomainQuestionnaireClassifier(
          bundle: bundle,
          timeout: const Duration(seconds: 2),
        ).classify(session),
        throwsA(matcher),
      );
      expect(session.toMap(), before);
    });
  }
  test(
    'New provenance round-trips without probabilities or fabricated version',
    () {
      final result = fixtureDomainResult(newMLSession([0, 3, 6, 8]));
      final data = result.toMap();
      expect(data['resultMethod'], 'questionnaire_ml');
      expect(data.keys, isNot(contains('modelVersion')));
      expect(
        jsonEncode(data, toEncodable: (_) => 'timestamp'),
        isNot(contains('confidence')),
      );
      final restored = MLScreeningResult.fromMap(data);
      expect(restored.toMap(), data);
      expect(restored.referralRecommended, true);
    },
  );
  test(
    'Saved result is reused without duplicate inference or session mutation',
    () async {
      final session = newMLSession([0, 3, 6, 8]);
      final store = FakeFirestoreService(),
          classifier = FixtureDomainClassifier();
      final controller = MLResultController(
        session: session,
        store: store,
        inference: AIInferenceService(classifier: classifier),
        isAuthorized: () => true,
      );
      await controller.run();
      await controller.run();
      expect(controller.status, MLResultStatus.ready);
      expect(classifier.calls, 1);
      expect(store.mlResults.length, 1);
      expect(store.sessionWrites, 0);
      controller.dispose();
    },
  );
  test(
    'Successful ML PDF is clean; historical method remains accurate',
    () async {
      final session = newMLSession([0, 3, 6, 8]);
      final older = rubricFixture([8, 3, 6, 0]);
      final report = CareReport(
        childName: 'QA child',
        screenings: [session, older],
        support: const SupportSnapshot(),
        createdAt: DateTime(2026),
        results: [fixtureDomainResult(session)],
      );
      final text = report.lines.join('\n');
      expect(
        text,
        contains('Screening method: Questionnaire-based ML screening'),
      );
      expect(text, contains('Screening method: Saved questionnaire responses'));
      expect(text, contains('Motor: 8/10 — Severe'));
      expect(text, contains('does not provide a medical diagnosis'));
      for (final forbidden in [
        'Project screening rubric',
        'trained ML prediction',
        'combined output',
        'No saved AI result',
        'automatic phase',
        'confidence',
        'modelArtifactHash',
      ]) {
        expect(text, isNot(contains(forbidden)));
      }
      expect((await ReportService().generate(report)).take(4), [
        37,
        80,
        68,
        70,
      ]);
    },
  );
  for (final domain in ScreeningDomain.values) {
    testWidgets(
      '${domain.name} Severe result exposes Referral without an average',
      (tester) async {
        final scores = [0, 0, 0, 0]..[domain.index] = 8;
        final session = newMLSession(scores);
        final store = FakeFirestoreService();
        final state = AppState(
          authService: FakeAuthService(current: parent),
          store: store,
          aiInference: AIInferenceService(
            classifier: FixtureDomainClassifier(),
          ),
        );
        state.start();
        await flush();
        await state.addChild(testChild(id: session.childId));
        await flush();
        await tester.pumpWidget(
          AppScope(
            state: state,
            child: MaterialApp(
              home: MLResultScreen(session: session, childName: 'QA child'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Referral recommended'), findsOneWidget);
        expect(find.text('View Referral Options'), findsOneWidget);
        expect(find.text('Project screening rubric'), findsNothing);
        expect(
          store.mlResults.values.single.domains[domain]!.predictedClass,
          'Severe',
        );
        await tester.pumpWidget(const SizedBox());
        state.dispose();
      },
    );
  }
}
