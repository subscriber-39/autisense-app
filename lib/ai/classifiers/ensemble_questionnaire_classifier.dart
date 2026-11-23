import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../models/screening_question.dart';
import '../../models/screening_session.dart';
import '../../data/screening_questions.dart';
import '../models/ensemble_models.dart';
import '../models/domain_models.dart' show DomainPrediction;
import '../../services/project_screening_rubric.dart';
import '../models/ai_errors.dart';
import '../models/ml_screening_result.dart';
import 'screening_classifier.dart';
import 'tflite_screening_classifier.dart';

void validateEnsembleTensorContract(
  List<List<int>> inputShapes,
  List<TensorType> inputTypes,
  List<List<int>> outputShapes,
  List<TensorType> outputTypes,
) {
  if (inputShapes.length != 1 ||
      outputShapes.length != 1 ||
      !listEquals(inputShapes.single, [1, 10]) ||
      !listEquals(outputShapes.single, [1, 4]) ||
      !listEquals(inputTypes, [TensorType.float32]) ||
      !listEquals(outputTypes, [TensorType.float32])) {
    throw const ModelConfigurationException();
  }
}

// All native model work runs off the UI isolate. Each interpreter is private to
// this request. No image, profile or account data enters this worker.
List<int> _runDomains(
  (List<Uint8List>, List<List<double>>, Map<String, dynamic>) request,
) {
  validateEnsembleVectorMetadata(request.$3);
  final indices = <int>[];
  for (final domain in ScreeningDomain.values) {
    Interpreter? interpreter;
    try {
      final bytes = request.$1[domain.index];
      if (sha256.convert(bytes).toString() != EnsembleModels.hashes[domain]) {
        throw const ModelConfigurationException();
      }
      interpreter = Interpreter.fromBuffer(bytes);
      validateEnsembleTensorContract(
        interpreter.getInputTensors().map((t) => t.shape).toList(),
        interpreter.getInputTensors().map((t) => t.type).toList(),
        interpreter.getOutputTensors().map((t) => t.shape).toList(),
        interpreter.getOutputTensors().map((t) => t.type).toList(),
      );
      for (final vector
          in (request.$3['domains'] as Map)[domain.name] as List) {
        final input = [
          ...(vector['q'] as List).map((v) => (v as num).toDouble()),
        ];
        final actual = [List<double>.filled(4, 0)];
        interpreter.run([input], actual);
        final index = TFLiteScreeningClassifier.validatedPrediction(
          actual.single,
        );
        if (EnsembleModels.labels[index] != vector['expectedClass']) {
          throw const ModelConfigurationException();
        }
        for (var i = 0; i < 4; i++) {
          if ((actual.single[i] - (vector['expectedOutput'][i] as num)).abs() >
              EnsembleModels.tolerance) {
            throw const ModelConfigurationException();
          }
        }
      }
      final actual = [List<double>.filled(4, 0)];
      interpreter.run([request.$2[domain.index]], actual);
      indices.add(TFLiteScreeningClassifier.validatedPrediction(actual.single));
    } on AIException {
      rethrow;
    } catch (_) {
      throw const ModelInferenceException();
    } finally {
      interpreter?.close();
    }
  }
  return indices;
}

void validateEnsembleVectorMetadata(Map<String, dynamic> contract) {
  final domains = contract['domains'];
  if (contract['questionnaireVersion'] != ScreeningQuestions.version ||
      contract['answerEncoding']?['yes'] != 1 ||
      contract['answerEncoding']?['no'] != 0 ||
      !listEquals(contract['featureOrder'] as List?, [
        for (var i = 1; i <= 10; i++) 'Q$i',
      ]) ||
      !listEquals(
        contract['classIndexOrder'] as List?,
        EnsembleModels.labels,
      ) ||
      !listEquals(contract['inputShape'] as List?, [1, 10]) ||
      !listEquals(contract['outputShape'] as List?, [1, 4]) ||
      contract['inputType'] != 'float32' ||
      contract['outputType'] != 'float32' ||
      contract['tolerance'] != EnsembleModels.tolerance ||
      domains is! Map ||
      domains.length != 4) {
    throw const ModelConfigurationException();
  }
  for (final domain in ScreeningDomain.values) {
    final vectors = domains[domain.name];
    if (vectors is! List || vectors.length != 4) {
      throw const ModelConfigurationException();
    }
    for (var i = 0; i < 4; i++) {
      final vector = vectors[i];
      final q = vector['q'];
      final output = vector['expectedOutput'];
      if (q is! List ||
          q.length != 10 ||
          q.any((v) => v != 0 && v != 1) ||
          vector['expectedClass'] != EnsembleModels.labels[i] ||
          output is! List ||
          output.length != 4 ||
          output.any((v) => v is! num || !v.isFinite || v < 0 || v > 1)) {
        throw const ModelConfigurationException();
      }
    }
  }
}

void _worker(
  (SendPort, List<Uint8List>, List<List<double>>, Map<String, dynamic>) request,
) {
  try {
    request.$1.send(_runDomains((request.$2, request.$3, request.$4)));
  } catch (_) {
    request.$1.send(null);
  }
}

class EnsembleQuestionnaireClassifier implements ScreeningClassifier {
  EnsembleQuestionnaireClassifier({
    AssetBundle? bundle,
    this.timeout = const Duration(seconds: 12),
  }) : bundle = bundle ?? rootBundle;
  final AssetBundle bundle;
  final Duration timeout;

  @override
  Future<MLScreeningResult> classify(ScreeningSession session) async {
    // Historical sessions never become ML results by opening their history.
    if (!EnsembleModels.accepts(session)) throw const ModelNotFoundException();
    final features = EnsembleModels.features(session);
    // Display scoring remains independent of the raw model inputs.
    final displayScores = ProjectScreeningRubric.score(session).scores;
    final clock = Stopwatch()..start();
    final bytes = <Uint8List>[];
    Map<String, dynamic> contract;
    try {
      for (final domain in ScreeningDomain.values) {
        final data = await bundle
            .load(EnsembleModels.path(domain))
            .timeout(timeout - clock.elapsed);
        bytes.add(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
      contract = jsonDecode(
        await bundle
            .loadString('assets/models/ensemble/validation_vectors.json')
            .timeout(timeout - clock.elapsed),
      ) as Map<String, dynamic>;
    } on TimeoutException {
      rethrow;
    } catch (_) {
      throw const ModelNotFoundException();
    }
    final port = ReceivePort();
    Isolate? isolate;
    var finished = false;
    try {
      final pending = Isolate.spawn(
        _worker,
        (
          port.sendPort,
          bytes,
          [for (final domain in ScreeningDomain.values) features[domain]!],
          contract,
        ),
        onError: port.sendPort,
        onExit: port.sendPort,
      );
      // If spawn itself arrives after timeout, terminate its late worker too.
      unawaited(
        pending.then((worker) {
          if (finished) worker.kill(priority: Isolate.immediate);
        }, onError: (Object _, StackTrace _) {}),
      );
      isolate = await pending.timeout(timeout - clock.elapsed);
      final response = await port.first.timeout(timeout - clock.elapsed);
      if (response is! List<int> || response.length != 4) {
        throw const ModelInferenceException();
      }
      return MLScreeningResult.domainResult(
        resultMethod: EnsembleModels.resultMethod,
        sessionId: session.sessionId,
        childId: session.childId,
        parentId: session.parentId,
        createdAt: DateTime.now(),
        domains: {
          for (final domain in ScreeningDomain.values)
            domain: DomainPrediction(
              domain: domain,
              riskScore: displayScores[domain]!,
              predictedClass: EnsembleModels.labels[response[domain.index]],
              modelArtifactHash: EnsembleModels.hashes[domain]!,
            ),
        },
      );
    } finally {
      finished = true;
      isolate?.kill(priority: Isolate.immediate);
      port.close();
    }
  }
}
