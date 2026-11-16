import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/ai/models/domain_models.dart';
import 'package:autism_care_app/ai/classifiers/ensemble_questionnaire_classifier.dart';
import 'package:autism_care_app/ai/classifiers/tflite_screening_classifier.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/models/screening_question.dart';

import 'client_reconciliation_test.dart' show rubricFixture;

void main() {
  for (final domain in ScreeningDomain.values) {
    test('${domain.name}: original source and rebuilt hashes remain distinct', () {
      expect(
        sha256
            .convert(
              File(
                'model_sources/ensemble/client-originals/${domain.name}_rf_xgb_lr_ensemble.tflite',
              ).readAsBytesSync(),
            )
            .toString(),
        EnsembleModels.sourceHashes[domain],
      );
      expect(
        EnsembleModels.sourceHashes[domain],
        isNot(EnsembleModels.hashes[domain]),
      );
      expect(
        sha256
            .convert(File(EnsembleModels.path(domain)).readAsBytesSync())
            .toString(),
        EnsembleModels.hashes[domain],
      );
    });
    test('${domain.name}: candidate raw ten-answer order, no risk feature', () {
      for (final score in [0, 3, 6, 8, 10]) {
        final s = rubricFixture(List.filled(4, score))
            .copyWith(classifierVersion: EnsembleModels.sessionMethod);
        final raw = s.answers
            .where((a) => a.domain == domain)
            .map((a) => a.response ? 1.0 : 0.0)
            .toList();
        final features = EnsembleModels.features(s)[domain]!;
        expect(features, raw);
        expect(features.length, 10);
      }
    });
  }
  test('Candidate rejects historical and incomplete sessions', () {
    final old = rubricFixture([0, 3, 6, 8])
        .copyWith(classifierVersion: DomainModels.sessionMethod);
    expect(() => EnsembleModels.features(old), throwsException);
    expect(
      () => EnsembleModels.features(
        old.copyWith(
          classifierVersion: EnsembleModels.sessionMethod,
          isComplete: false,
        ),
      ),
      throwsException,
    );
  });
  test(
    'Passed native/source parity gates select only rebuilt ensemble inference',
    () {
      expect(
        AIInferenceService().classifier,
        isA<EnsembleQuestionnaireClassifier>(),
      );
      expect(DomainModels.resultMethod, 'questionnaire_ml');
    },
  );
  test(
    'Probability validator rejects invalid, nonfinite and ambiguous outputs',
    () {
      for (final values in <List<double>>[
        [double.nan, 0, 0, 1],
        [double.infinity, 0, 0, 0],
        [-0.1, 0.1, 0, 1],
        [1.1, 0, 0, 0],
        [0, 0, 0, 0],
        [0.5, 0.5, 0, 0],
        [1, 0, 0],
      ]) {
        expect(
          () => TFLiteScreeningClassifier.validatedPrediction(values),
          throwsException,
        );
      }
    },
  );
}
