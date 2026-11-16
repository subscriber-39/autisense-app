// Native source-parity gate; does not initialize Firebase or activate inference.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:autism_care_app/ai/classifiers/tflite_screening_classifier.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const preflight = bool.fromEnvironment('AUTISENSE_ENSEMBLE_PREFLIGHT');
  const base = preflight
      ? 'assets/models/ensemble_preflight'
      : 'assets/models/ensemble';
  final reports = <String, Object?>{};
  for (final domain in ['social', 'speech', 'cognitive', 'motor']) {
    testWidgets('$domain: rebuilt ensemble exactly matches 1024 source rows', (
      tester,
    ) async {
      final reference = jsonDecode(
        await rootBundle.loadString('$base/source_tables.json'),
      ) as Map;
      final source = reference['domains'][domain] as Map;
      expect(source['mappingProven'], true);
      final table = source['table'] as List;
      final weights = (source['weightsQ1ToQ10'] as List).cast<int>();
      expect(table.length, 1024);
      final data = await rootBundle.load(
        '$base/${domain}_rf_xgb_lr_ensemble_v2.tflite',
      );
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      expect(sha256.convert(bytes).toString(), source['rebuiltSha256']);
      final clock = Stopwatch()..start();
      Interpreter? interpreter;
      var executions = 0, mismatches = 0;
      var maxDifference = 0.0, maxSumError = 0.0;
      final rows = <int>{};
      final report = <String, Object?>{
        'sourceSha256': source['sourceSha256'],
        'rebuiltSha256': source['rebuiltSha256'],
      };
      try {
        interpreter = Interpreter.fromBuffer(bytes);
        interpreter.allocateTensors();
        report['loadMicros'] = clock.elapsedMicroseconds;
        final input = interpreter.getInputTensors().single;
        final output = interpreter.getOutputTensors().single;
        expect(input.shape, [1, 10]);
        expect(input.type, TensorType.float32);
        expect(input.name, 'questionnaire_answers');
        expect(output.shape, [1, 4]);
        expect(output.type, TensorType.float32);
        expect(output.name, 'severity_probabilities');
        for (var mask = 0; mask < 1024; mask++) {
          // Enumeration order is deliberately independent of source row order.
          final raw = List.generate(10, (q) => ((mask >> q) & 1).toDouble());
          var row = 0;
          for (var q = 0; q < 10; q++) {
            row += raw[q].toInt() * weights[q];
          }
          rows.add(row);
          final expected = (table[row] as List).cast<num>();
          final actual = [List<double>.filled(4, 0)];
          interpreter.run([raw], actual);
          final index = TFLiteScreeningClassifier.validatedPrediction(
            actual.single,
          );
          final expectedIndex = expected.indexOf(expected.reduce(max));
          if (index != expectedIndex) mismatches++;
          for (var i = 0; i < 4; i++) {
            expect(actual.single[i].isFinite, true);
            maxDifference = max(
              maxDifference,
              (actual.single[i] - expected[i]).abs(),
            );
          }
          maxSumError = max(
            maxSumError,
            (actual.single.reduce((a, b) => a + b) - 1).abs(),
          );
          final repeated = [List<double>.filled(4, 0)];
          interpreter.run([raw], repeated);
          expect(repeated, actual);
          executions++;
        }
        expect(rows.length, 1024);
        expect(mismatches, 0);
        expect(
          maxDifference,
          0,
          reason: 'Exact FLOAT32 source table must be preserved',
        );
        expect(maxSumError, lessThanOrEqualTo(1e-6));
      } finally {
        interpreter?.close();
        report.addAll({
          'executions': executions,
          'argmaxMismatches': mismatches,
          'maximumProbabilityDifference': executions == 0
              ? null
              : maxDifference,
          'maximumProbabilitySumError': executions == 0 ? null : maxSumError,
          'interpreterCreated': interpreter != null,
          'interpreterDisposed': interpreter?.isDeleted,
        });
        reports[domain] = report;
        final dir = await getApplicationDocumentsDirectory();
        await File('${dir.path}/build8-rebuilt-native.json')
            .writeAsString(const JsonEncoder.withIndent('  ').convert(reports));
      }
      expect(interpreter.isDeleted, true);
      // ignore: avoid_print
      print('Native ensemble $domain: ${jsonEncode(report)}');
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
