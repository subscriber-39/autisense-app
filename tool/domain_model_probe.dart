// Offline compatibility probe only. Never imported by application runtime.
// Both encodings below are hypotheses, not declarations of training semantics.
import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_question.dart';

const suppliedModelHashes = {
  ScreeningDomain.social:
      '251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f',
  ScreeningDomain.speech:
      '734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321',
  ScreeningDomain.cognitive:
      'fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124',
  ScreeningDomain.motor:
      '63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312',
};

String suppliedModelPath(ScreeningDomain domain) =>
    'assets/models/ml/${domain.name}_xgboost.tflite';

void validateDomainTensors(
  List<List<int>> inputs,
  List<TensorType> inputTypes,
  List<List<int>> outputs,
  List<TensorType> outputTypes,
) {
  if (inputs.length != 1 ||
      outputs.length != 1 ||
      !listEquals(inputs.single, [1, 11]) ||
      !listEquals(outputs.single, [1, 4]) ||
      !listEquals(inputTypes, [TensorType.float32]) ||
      !listEquals(outputTypes, [TensorType.float32])) {
    throw StateError('Incompatible domain model tensor contract');
  }
}

List<bool> probeAnswers(int mask) {
  if (mask < 0 || mask >= 1024) throw RangeError.value(mask);
  return List.generate(10, (i) => mask & (1 << i) != 0);
}

int probeRisk(ScreeningDomain domain, List<bool> yesAnswers) {
  if (yesAnswers.length != 10) throw ArgumentError('Ten answers required');
  final questions = ScreeningQuestions.all
      .where((q) => q.domain == domain)
      .toList();
  return List.generate(
    10,
    (i) => yesAnswers[i] == questions[i].riskResponse,
  ).where((risk) => risk).length;
}

List<double> probeFeatures(
  ScreeningDomain domain,
  List<bool> answers, {
  required bool yesIsOne,
}) => [
  for (final answer in answers) answer == yesIsOne ? 1.0 : 0.0,
  probeRisk(domain, answers).toDouble(),
];

int probabilityIndex(List<double> values) {
  if (values.length != 4 ||
      values.any((v) => !v.isFinite || v < 0 || v > 1) ||
      (values.fold<double>(0, (a, b) => a + b) - 1).abs() > 0.001) {
    throw StateError('Invalid probabilities');
  }
  final largest = values.reduce((a, b) => a > b ? a : b);
  if (values.where((v) => v == largest).length != 1) {
    throw StateError('Ambiguous argmax');
  }
  return values.indexOf(largest);
}

Iterable<List<String>> _permutations(List<String> values) sync* {
  if (values.isEmpty) {
    yield [];
  } else {
    for (final value in values) {
      for (final rest in _permutations(
        values.where((v) => v != value).toList(),
      )) {
        yield [value, ...rest];
      }
    }
  }
}

// Search every class permutation; do not assume ascending severity indices.
Map<String, Object?> summarizeProbe(List<Map<String, Object?>> rows) {
  var bestCount = -1;
  final bestOrders = <List<String>>[];
  for (final order in _permutations(['Low', 'Mild', 'Moderate', 'Severe'])) {
    final matches = rows
        .where(
          (r) => r['index'] is int && order[r['index'] as int] == r['expected'],
        )
        .length;
    if (matches > bestCount) {
      bestCount = matches;
      bestOrders.clear();
    }
    if (matches == bestCount) bestOrders.add(order);
  }
  final unique = bestOrders.length == 1;
  return {
    'tested': rows.length,
    'matched': bestCount,
    'bestClassIndexOrders': bestOrders,
    'mappingProvenForHypothesis': unique && bestCount == 1024,
    'mismatches': [
      for (final row in rows)
        if (!unique ||
            row['index'] is! int ||
            bestOrders.single[row['index'] as int] != row['expected'])
          row,
    ],
  };
}
