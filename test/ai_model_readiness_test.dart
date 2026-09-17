import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:autism_care_app/ai/app_ai_config.dart';
import 'package:autism_care_app/ai/classifiers/tflite_screening_classifier.dart';
import 'package:autism_care_app/ai/models/ai_errors.dart';
import 'package:autism_care_app/ai/models/ai_model_metadata.dart';
import 'package:autism_care_app/ai/services/model_loader.dart';

import 'phase_three_ai_test.dart' show metadataFixture, MemoryBundle;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final count in [15, 60]) {
    test('Reject obsolete $count feature metadata and native contract', () {
      expect(
        () => AIModelMetadata.fromMap({
          ...metadataFixture(),
          'inputShape': [1, count],
        }),
        throwsA(isA<ModelConfigurationException>()),
      );
      expect(
        () => TFLiteScreeningClassifier.validateTensorContract(
          [
            [1, count],
          ],
          [TensorType.float32],
          [
            [1, 4],
          ],
          [TensorType.float32],
        ),
        throwsA(isA<ModelConfigurationException>()),
      );
    });
  }
  test('Accept supported aggregate tensor contract only', () {
    TFLiteScreeningClassifier.validateTensorContract(
      [
        [1, 40],
      ],
      [TensorType.float32],
      [
        [1, 4],
      ],
      [TensorType.float32],
    );
  });
  for (final contract in [
    (
      <List<int>>[],
      <TensorType>[],
      [
        [1, 4],
      ],
      [TensorType.float32],
    ),
    (
      [
        [1, 40],
        [1, 40],
      ],
      [TensorType.float32, TensorType.float32],
      [
        [1, 4],
      ],
      [TensorType.float32],
    ),
    (
      [
        [1, 40],
      ],
      [TensorType.int32],
      [
        [1, 4],
      ],
      [TensorType.float32],
    ),
    (
      [
        [1, 40],
      ],
      [TensorType.float32],
      [
        [1, 4],
      ],
      [TensorType.int32],
    ),
    (
      [
        [1, 40],
      ],
      [TensorType.float32],
      [
        [1, 3],
      ],
      [TensorType.float32],
    ),
    (
      [
        [1, 40],
      ],
      [TensorType.float32],
      <List<int>>[],
      <TensorType>[],
    ),
  ].indexed) {
    test('Reject incompatible native tensor contract ${contract.$1}', () {
      final c = contract.$2;
      expect(
        () => TFLiteScreeningClassifier.validateTensorContract(
          c.$1,
          c.$2,
          c.$3,
          c.$4,
        ),
        throwsA(isA<ModelConfigurationException>()),
      );
    });
  }
  for (final expectedClass in [null, 'Severe', 'Low']) {
    test('Reject missing or inconsistent provider class $expectedClass', () {
      final metadata = metadataFixture();
      final vector = (metadata['validationVectors'] as List).single as Map;
      if (expectedClass == null) {
        vector.remove('expectedClass');
      } else {
        vector['expectedClass'] = expectedClass;
      }
      expect(
        () => AIModelMetadata.fromMap(metadata),
        throwsA(isA<ModelConfigurationException>()),
      );
    });
  }
  test(
    'Provider label order determines expected class without guessed indices',
    () {
      final metadata = metadataFixture();
      metadata['outputLabels'] = [
        'Mild',
        'Severe',
        'Moderate',
        'No ASD Indicators',
      ];
      (metadata['validationVectors'] as List).single['expectedClass'] =
          'Severe';
      expect(AIModelMetadata.fromMap(metadata).labels[1], 'Severe');
    },
  );
  test('Reject corrupt binary before native interpreter creation', () async {
    await expectLater(
      ModelLoader(
        bundle: MemoryBundle({
          'assets/models/model_config.json': jsonEncode({
            'questionnaire': metadataFixture(),
          }),
          'assets/models/questionnaire_model.tflite': 'invalid binary payload',
        }),
      ).load(const AppAIConfig()),
      throwsA(isA<ModelConfigurationException>()),
    );
  });
  test('Reject infinity without fabricating a prediction', () {
    expect(
      () => TFLiteScreeningClassifier.validatedPrediction([
        double.infinity,
        0,
        0,
        0,
      ]),
      throwsA(isA<ModelInferenceException>()),
    );
  });
}
