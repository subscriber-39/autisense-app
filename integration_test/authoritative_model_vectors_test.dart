// Client-supplied vectors. This gate does not enable application inference.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:autism_care_app/models/screening_question.dart';

import '../tool/domain_model_probe.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final reports = <String, Object?>{};
  for (final domain in ScreeningDomain.values) {
    testWidgets('${domain.name}: four authoritative outputs at 1e-5', (
      tester,
    ) async {
      final contract = jsonDecode(
        await rootBundle.loadString('assets/models/ml/validation_vectors.json'),
      ) as Map;
      final vectors = (contract['domains'] as Map)[domain.name] as List;
      final bytes = await rootBundle.load(suppliedModelPath(domain));
      final data = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      expect(sha256.convert(data).toString(), suppliedModelHashes[domain]);
      final rows = <Map<String, Object?>>[];
      Interpreter? interpreter;
      try {
        interpreter = Interpreter.fromBuffer(data);
        validateDomainTensors(
          interpreter.getInputTensors().map((t) => t.shape).toList(),
          interpreter.getInputTensors().map((t) => t.type).toList(),
          interpreter.getOutputTensors().map((t) => t.shape).toList(),
          interpreter.getOutputTensors().map((t) => t.type).toList(),
        );
        for (final vector in vectors) {
          final q = (vector['q'] as List).cast<int>();
          final features = probeFeatures(
            domain,
            q.map((v) => v == 1).toList(),
            yesIsOne: true,
          );
          final expected = (vector['expectedOutput'] as List).cast<num>();
          final output = [List<double>.filled(4, 0)];
          interpreter.run([features], output);
          final index = probabilityIndex(output.single);
          final actualClass = (contract['classIndexOrder'] as List)[index];
          final differences = List.generate(
            4,
            (i) => (output.single[i] - expected[i]).abs(),
          );
          final passed =
              features.last == vector['riskScore'] &&
              actualClass == vector['expectedClass'] &&
              differences.every((v) => v <= 1e-5);
          rows.add({
            'q': q,
            'riskScore': features.last,
            'expectedRiskScore': vector['riskScore'],
            'expectedClass': vector['expectedClass'],
            'actualClass': actualClass,
            'expectedOutput': expected,
            'actualOutput': output.single,
            'absoluteDifferences': differences,
            'passed': passed,
          });
          // Synthetic reference data only, never a real questionnaire.
          // ignore: avoid_print
          print(
            '${domain.name} ${vector['expectedClass']}: ${passed ? 'PASS' : 'FAIL'} '
            'actual=${output.single} absoluteDifferences=$differences',
          );
        }
      } finally {
        interpreter?.close();
        reports[domain.name] = {
          'sha256': suppliedModelHashes[domain],
          'interpreterClosed': interpreter?.isDeleted ?? false,
          'vectors': rows,
        };
        final directory = await getApplicationDocumentsDirectory();
        await File('${directory.path}/authoritative-model-vectors.json')
            .writeAsString(
              const JsonEncoder.withIndent('  ').convert({
                'encoding': 'Yes=1, No=0; raw Q values',
                'tolerance': 1e-5,
                'domains': reports,
              }),
            );
      }
      expect(rows.length, 4);
      expect(
        rows.every((row) => row['passed'] == true),
        true,
        reason: 'Authoritative output mismatch: STOP activation; see native evidence',
      );
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
