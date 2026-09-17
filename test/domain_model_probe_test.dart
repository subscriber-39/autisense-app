import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/ai/models/domain_model_contract.dart';

import '../tool/domain_model_probe.dart';

void main() {
  const reverse = {
    ScreeningDomain.social: [9],
    ScreeningDomain.speech: [4, 7, 10],
    ScreeningDomain.cognitive: [4, 5, 10],
    ScreeningDomain.motor: [1, 3, 5, 7, 9],
  };
  for (final domain in ScreeningDomain.values) {
    test('${domain.name}: imported artifact matches supplied hash', () {
      final bytes = File(suppliedModelPath(domain)).readAsBytesSync();
      expect(sha256.convert(bytes).toString(), suppliedModelHashes[domain]);
      expect(String.fromCharCodes(bytes.sublist(4, 8)), 'TFL3');
    });
    test(
      '${domain.name}: all features obey explicit candidate encoding and risk',
      () {
        final seen = <String>{};
        for (var mask = 0; mask < 1024; mask++) {
          final answers = probeAnswers(mask);
          seen.add(answers.join());
          var expectedRisk = 0;
          for (var i = 0; i < 10; i++) {
            if (answers[i] == reverse[domain]!.contains(i + 1)) expectedRisk++;
          }
          for (final yesIsOne in [true, false]) {
            final features = probeFeatures(domain, answers, yesIsOne: yesIsOne);
            expect(features.length, 11);
            expect(features.last, expectedRisk.toDouble());
            expect(features.take(10), [
              for (final answer in answers) answer == yesIsOne ? 1.0 : 0.0,
            ]);
          }
        }
        expect(seen.length, 1024);
      },
    );
  }
  test('Reject wrong tensor count, shape and dtype without adapting', () {
    for (final inputs in <List<List<int>>>[
      [],
      [
        [1, 10],
      ],
      [
        [1, 15],
      ],
      [
        [1, 40],
      ],
      [
        [1, 11],
        [1, 11],
      ],
    ]) {
      expect(
        () => validateDomainTensors(
          inputs,
          [TensorType.float32],
          [
            [1, 4],
          ],
          [TensorType.float32],
        ),
        throwsStateError,
      );
    }
    for (final outputs in <List<List<int>>>[
      [],
      [
        [1, 3],
      ],
      [
        [4],
      ],
      [
        [1, 4],
        [1, 4],
      ],
    ]) {
      expect(
        () => validateDomainTensors(
          [
            [1, 11],
          ],
          [TensorType.float32],
          outputs,
          [TensorType.float32],
        ),
        throwsStateError,
      );
    }
    expect(
      () => validateDomainTensors(
        [
          [1, 11],
        ],
        [TensorType.int32],
        [
          [1, 4],
        ],
        [TensorType.float32],
      ),
      throwsStateError,
    );
    expect(
      () => validateDomainTensors(
        [
          [1, 11],
        ],
        [TensorType.float32],
        [
          [1, 4],
        ],
        [TensorType.int32],
      ),
      throwsStateError,
    );
    validateDomainTensors(
      [
        [1, 11],
      ],
      [TensorType.float32],
      [
        [1, 4],
      ],
      [TensorType.float32],
    );
  });
  test('Invalid probabilities and ties cannot produce classification', () {
    for (final values in <List<double>>[
      [double.nan, 0, 0, 1],
      [double.infinity, 0, 0, 0],
      [-0.1, 0.2, 0.2, 0.7],
      [1.1, 0, 0, 0],
      [0.2, 0.2, 0.2, 0.2],
      [0.5, 0.5, 0, 0],
      [1],
    ]) {
      expect(() => probabilityIndex(values), throwsStateError);
    }
    expect(probabilityIndex([0.1, 0.6, 0.2, 0.1]), 1);
  });
  test(
    'Mapping is discovered across all permutations and disagreements retained',
    () {
      final rows = List.generate(
        1024,
        (i) => <String, Object?>{
          'index': i % 4,
          'expected': ['Severe', 'Low', 'Moderate', 'Mild'][i % 4],
        },
      );
      final summary = summarizeProbe(rows);
      expect(summary['bestClassIndexOrders'], [
        ['Severe', 'Low', 'Moderate', 'Mild'],
      ]);
      expect(summary['mappingProvenForHypothesis'], true);
      rows[0]['expected'] = 'Low';
      final failed = summarizeProbe(rows);
      expect(failed['matched'], 1023);
      expect(failed['mappingProvenForHypothesis'], false);
      expect(failed['mismatches'], [rows[0]]);
    },
  );
  test(
    'Obsolete aggregate configuration and exploratory probe remain disabled',
    () {
      expect(DomainModelContract.inferenceEnabled, false);
      final config = jsonDecode(
        File('assets/models/model_config.json').readAsStringSync(),
      );
      expect(config['questionnaire']['enabled'], false);
      expect(
        File('lib/main.dart').readAsStringSync(),
        isNot(contains('domain_model_probe')),
      );
    },
  );
}
