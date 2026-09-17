import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../models/screening_session.dart';
import '../app_ai_config.dart';
import '../models/ai_errors.dart';
import '../models/ml_screening_result.dart';
import '../preprocessing/questionnaire_preprocessor.dart';
import '../services/model_loader.dart';
import 'screening_classifier.dart';

/// Runs model loading, native validation and inference off the UI isolate.
List<double> _infer((LoadedQuestionnaireModel, List<List<double>>) request) {
  Interpreter? interpreter;
  try {
    interpreter = Interpreter.fromBuffer(request.$1.bytes);
    final inputs = interpreter.getInputTensors(),
        outputs = interpreter.getOutputTensors();
    TFLiteScreeningClassifier.validateTensorContract(
      inputs.map((t) => t.shape).toList(),
      inputs.map((t) => t.type).toList(),
      outputs.map((t) => t.shape).toList(),
      outputs.map((t) => t.type).toList(),
    );
    for (final vector in request.$1.metadata.validationVectors) {
      final actual = [List<double>.filled(4, 0)];
      interpreter.run([
        (vector['input'] as List).map((v) => (v as num).toDouble()).toList(),
      ], actual);
      final expected = vector['output'] as List;
      for (var i = 0; i < 4; i++) {
        if (!actual[0][i].isFinite ||
            (actual[0][i] - (expected[i] as num)).abs() >
                (vector['tolerance'] as num)) {
          throw const ModelConfigurationException();
        }
      }
      final index = TFLiteScreeningClassifier.validatedPrediction(
        actual.single,
      );
      if (request.$1.metadata.labels[index] != vector['expectedClass']) {
        throw const ModelConfigurationException();
      }
    }
    final output = [List<double>.filled(4, 0)];
    interpreter.run(request.$2, output);
    return output.single;
  } on AIException {
    rethrow;
  } catch (_) {
    throw const ModelInferenceException();
  } finally {
    interpreter?.close();
  }
}

class TFLiteScreeningClassifier implements ScreeningClassifier {
  static void validateTensorContract(
    List<List<int>> inputShapes,
    List<TensorType> inputTypes,
    List<List<int>> outputShapes,
    List<TensorType> outputTypes,
  ) {
    if (inputShapes.length != 1 ||
        outputShapes.length != 1 ||
        !listEquals(inputShapes.single, [1, 40]) ||
        !listEquals(outputShapes.single, [1, 4]) ||
        !listEquals(inputTypes, [TensorType.float32]) ||
        !listEquals(outputTypes, [TensorType.float32])) {
      throw const ModelConfigurationException();
    }
  }

  TFLiteScreeningClassifier({
    this.config = const AppAIConfig(),
    ModelLoader? loader,
  }) : loader = loader ?? ModelLoader();
  final AppAIConfig config;
  final ModelLoader loader;
  @override
  Future<MLScreeningResult> classify(ScreeningSession session) async {
    final model = await loader.load(config);
    final input = QuestionnairePreprocessor().prepare(session, model.metadata);
    final values = await compute(_infer, (model, input));
    final index = validatedPrediction(values);
    return MLScreeningResult(
      sessionId: session.sessionId,
      childId: session.childId,
      parentId: session.parentId,
      modelName: model.metadata.name,
      modelVersion: model.metadata.version,
      predictedSeverity: model.metadata.labels[index],
      createdAt: DateTime.now(),
      isDevelopmentResult: false,
      questionnaireVersion: session.questionnaireVersion,
      metadataVersion: model.metadata.metadataVersion,
      confidenceScore: values[index],
      confidenceInterpretation: 'model-probability-not-calibrated',
    );
  }

  static int validatedPrediction(List<double> values) {
    if (values.length != 4 ||
        values.any((v) => !v.isFinite || v < 0 || v > 1) ||
        (values.fold<double>(0, (a, b) => a + b) - 1).abs() > 0.001) {
      throw const ModelInferenceException();
    }
    final largest = values.reduce((a, b) => a > b ? a : b);
    if (values.where((v) => v == largest).length != 1) {
      throw const ModelInferenceException();
    }
    return values.indexOf(largest);
  }
}
