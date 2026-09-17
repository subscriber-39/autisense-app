// Synthetic offline model preflight. No Firebase, profile data or activation.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/data/screening_questions.dart';

import '../tool/domain_model_probe.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final results = <String, Object?>{};
  for (final domain in ScreeningDomain.values) {
    testWidgets('${domain.name}: native contract and exhaustive compatibility', (
      tester,
    ) async {
      final bytes = await rootBundle.load(suppliedModelPath(domain));
      final data = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      expect(sha256.convert(data).toString(), suppliedModelHashes[domain]);
      Interpreter? interpreter;
      final report = <String, Object?>{'sha256': suppliedModelHashes[domain]};
      results[domain.name] = report;
      try {
        interpreter = Interpreter.fromBuffer(data);
        final inputs = interpreter.getInputTensors();
        final outputs = interpreter.getOutputTensors();
        validateDomainTensors(
          inputs.map((t) => t.shape).toList(),
          inputs.map((t) => t.type).toList(),
          outputs.map((t) => t.shape).toList(),
          outputs.map((t) => t.type).toList(),
        );
        report['input'] = {
          'name': inputs.single.name,
          'shape': inputs.single.shape,
          'dtype': inputs.single.type.name,
        };
        report['output'] = {
          'name': outputs.single.name,
          'shape': outputs.single.shape,
          'dtype': outputs.single.type.name,
        };
        final timer = Stopwatch()..start();
        for (final yesIsOne in [true, false]) {
          final rows = <Map<String, Object?>>[];
          var repeated = 0;
          for (var mask = 0; mask < 1024; mask++) {
            final answers = probeAnswers(mask);
            final features = probeFeatures(domain, answers, yesIsOne: yesIsOne);
            final risk = probeRisk(domain, answers);
            // Independent boundary oracle, not production classifier output.
            final expected = risk <= 2
                ? 'Low'
                : risk <= 5
                ? 'Mild'
                : risk <= 7
                ? 'Moderate'
                : 'Severe';
            final row = <String, Object?>{
              'mask': mask,
              'yesAnswers': answers,
              'features': features,
              'riskScore': risk,
              'expected': expected,
            };
            try {
              final output = [List<double>.filled(4, 0)];
              interpreter.run([features], output);
              row['output'] = [
                for (final value in output.single)
                  value.isFinite ? value : value.toString(),
              ];
              final index = probabilityIndex(output.single);
              final repeat = [List<double>.filled(4, 0)];
              interpreter.run([features], repeat);
              expect(
                repeat.single,
                output.single,
                reason: 'Nondeterministic $mask',
              );
              expect(probabilityIndex(repeat.single), index);
              repeated++;
              row['index'] = index;
            } catch (error) {
              row['error'] = error.runtimeType.toString();
            }
            rows.add(row);
          }
          final summary = summarizeProbe(rows);
          report[yesIsOne ? 'hypothesisYes1No0' : 'hypothesisYes0No1'] = {
            ...summary,
            'repeatedIdentically': repeated,
            'boundaries': [
              for (final risk in [0, 2, 3, 5, 6, 7, 8, 10])
                rows.firstWhere((r) => r['riskScore'] == risk),
            ],
          };
          // Only aggregate synthetic metrics in logcat; exact synthetic vectors
          // go to the local report. No answers from real children are used.
          // ignore: avoid_print
          print(
            '${domain.name} yesIsOne=$yesIsOne: ${summary['matched']}/1024; '
            'orders=${summary['bestClassIndexOrders']}; repeated=$repeated',
          );
        }
        report['elapsedMs'] = timer.elapsedMilliseconds;
      } finally {
        interpreter?.close();
        report['interpreterClosed'] = interpreter?.isDeleted ?? false;
        final directory = await getApplicationDocumentsDirectory();
        await File(
          '${directory.path}/domain-model-compatibility.json',
        ).writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'questionnaireVersion': ScreeningQuestions.version,
            'encodingStatus': 'hypotheses only; training metadata not supplied',
            'activationEnabled': false,
            'domains': results,
          }),
        );
      }
      expect(report['interpreterClosed'], true);
      // Compatibility failure must fail the gate, even though all four models
      // are still exercised and their complete disagreement reports are saved.
      expect(
        [report['hypothesisYes1No0'], report['hypothesisYes0No1']].any(
          (r) =>
              r is Map &&
              r['mappingProvenForHypothesis'] == true &&
              r['repeatedIdentically'] == 1024,
        ),
        true,
        reason:
            'Neither candidate encoding completely matches; activation blocked',
      );
    }, timeout: const Timeout(Duration(minutes: 4)));
  }
}
