import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/ai/models/domain_models.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/screens/screening/ml_result_screen.dart';
import 'package:autism_care_app/widgets/info_card.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import 'build7_ml_test.dart' show newMLSession, fixtureDomainResult;
import 'phase_five_test.dart' show host;

const forbiddenReportTerms = [
  'tflite',
  'tensorflow',
  'xgboost',
  'random forest',
  'logistic regression',
  'ensemble',
  'model hash',
  'sha-256',
  'inference',
  'tensor',
  'model version',
  'questionnaire_ml',
  'questionnaire_ensemble',
  'provenance',
  'debug',
  'firebase',
  'firestore',
  'autisense_screening_',
  'development-v1',
  'project screening rubric',
  'confidence',
  ' ml ',
  ' ai ',
];

void main() {
  test('Legacy, missing-result and empty PDFs omit technical metadata and confidence', () {
    final session = ScreeningSession.fromMap({
      ...newMLSession([0, 0, 0, 0]).toMap(),
      'questionnaireVersion': 'historical-v1',
      'classifierVersion': 'historical-v1',
    });
    final result = MLScreeningResult(
      sessionId: session.sessionId,
      childId: session.childId,
      parentId: session.parentId,
      modelName: 'TensorFlow Lite XGBoost',
      modelVersion: 'private-model-version',
      predictedSeverity: 'Moderate',
      createdAt: DateTime(2026),
      isDevelopmentResult: false,
      questionnaireVersion: session.questionnaireVersion,
      metadataVersion: 'internal-provenance',
      confidenceScore: .96,
      confidenceInterpretation: 'not-calibrated',
    );
    final before = result.toMap();
    for (final report in [
      CareReport(
        childName: 'Sample',
        screenings: [session],
        results: [result],
        support: const SupportSnapshot(),
        createdAt: DateTime(2026),
      ),
      CareReport(
        childName: 'Sample',
        screenings: [session],
        support: const SupportSnapshot(),
        createdAt: DateTime(2026),
      ),
      CareReport(
        childName: 'Sample',
        screenings: [],
        support: const SupportSnapshot(),
        createdAt: DateTime(2026),
      ),
    ]) {
      final text = report.lines.join('\n');
      for (final term in forbiddenReportTerms) {
        expect(text.toLowerCase(), isNot(contains(term)), reason: term);
      }
      expect(text, isNot(contains('96')));
      expect(text, contains(CareReport.disclaimer));
    }
    expect(result.toMap(), before);
  });
  for (final score in [0, 1, 3, 5, 7, 8, 10]) {
    testWidgets(
      'All four saved scores $score/10 use exact fraction, not probability',
      (tester) async {
        final result = fixtureDomainResult(newMLSession(List.filled(4, score)));
        final before = result.toMap();
        await tester.pumpWidget(
          host(ScreenContent(children: [MLResultDetails(result: result)])),
        );
        await tester.pumpAndSettle();
        for (final domain in ScreeningDomain.values) {
          final indicator = tester.widget<LinearProgressIndicator>(
            find.byKey(ValueKey('domain-score-${domain.name}')),
          );
          expect(indicator.value, score / 10);
          expect(indicator.semanticsValue, isNull);
        }
        expect(find.text('$score/10'), findsNWidgets(4));
        expect(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.value == '$score/10',
          ),
          findsNWidgets(4),
        );
        expect(result.toMap(), before);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final width in [360.0, 390.0, 430.0]) {
    for (final dark in [false, true]) {
      for (final language in ['en', 'ur']) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
            'Result bars ${width}dp dark=$dark $language scale=$scale',
            (tester) async {
              tester.view.physicalSize = Size(width, 800);
              tester.view.devicePixelRatio = 1;
              tester.platformDispatcher.textScaleFactorTestValue = scale;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );
              await tester.pumpWidget(
                host(
                  ScreenContent(
                    children: [
                      MLResultDetails(
                        result: fixtureDomainResult(
                          newMLSession([0, 3, 7, 10]),
                        ),
                      ),
                    ],
                  ),
                  dark: dark,
                  locale: Locale(language),
                ),
              );
              await tester.pumpAndSettle();
              for (final d in ScreeningDomain.values) {
                final bar = find.byKey(ValueKey('domain-score-${d.name}'));
                await tester.ensureVisible(bar);
                await tester.pumpAndSettle();
                expect(
                  Directionality.of(tester.element(bar)),
                  language == 'ur' ? TextDirection.rtl : TextDirection.ltr,
                );
                final rect = tester.getRect(bar);
                expect(rect.left, greaterThanOrEqualTo(0));
                expect(rect.right, lessThanOrEqualTo(width));
                expect(rect.width, greaterThan(150));
                expect(tester.takeException(), isNull);
              }
            },
          );
        }
      }
    }
  }
  test('Report reads stored classifications without recomputing answers', () {
    final session = newMLSession([0, 0, 0, 0]);
    final original = session.toMap();
    final result = MLScreeningResult.domainResult(
      sessionId: session.sessionId,
      childId: session.childId,
      parentId: session.parentId,
      createdAt: DateTime(2026),
      domains: {
        for (final d in ScreeningDomain.values)
          d: DomainPrediction(
            domain: d,
            riskScore: 8,
            predictedClass: 'Severe',
            modelArtifactHash: DomainModels.hashes[d]!,
          ),
      },
    );
    final report = CareReport(
      childName: 'Sample child',
      dateOfBirth: DateTime(2022, 9, 16),
      screenings: [session],
      results: [result],
      support: const SupportSnapshot(),
      createdAt: DateTime(2026, 11, 11),
    );
    final text = report.lines.join('\n');
    expect('Score: 8/10'.allMatches(text).length, 4);
    expect(text, contains(CareReport.referralGuidance));
    expect(text, contains('Date of birth: 16 Sep 2022'));
    expect(text, contains('Age at report date: 4 years 1 month'));
    for (final term in forbiddenReportTerms) {
      expect(text.toLowerCase(), isNot(contains(term)), reason: term);
    }
    expect(session.toMap(), original);
  });
  test('Result belonging to another child cannot enter PDF', () {
    final session = newMLSession([8, 0, 0, 0]);
    final result = fixtureDomainResult(session);
    final foreign = MLScreeningResult.fromMap({
      ...result.toMap(),
      'childId': 'different-child',
    });
    final report = CareReport(
      childName: 'Sample',
      screenings: [session],
      results: [foreign],
      support: const SupportSnapshot(),
      createdAt: DateTime(2026),
    );
    expect(report.lines.join('\n'), isNot(contains('Score:')));
    expect(
      report.lines.join('\n'),
      isNot(contains(CareReport.referralGuidance)),
    );
  });
}
