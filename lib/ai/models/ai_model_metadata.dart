import '../../data/screening_questions.dart';
import 'ai_errors.dart';
import 'ml_screening_result.dart';

/// Deliberately supports only an explicitly declared float32 [1,40] -> [1,4]
/// probability-vector contract. Other models fail closed instead of being guessed.
class AIModelMetadata {
  AIModelMetadata._(this.json);
  final Map<String, dynamic> json;
  String get name => json['modelName'] as String;
  String get version => json['version'] as String;
  String get metadataVersion => json['metadataVersion'] as String;
  String get questionnaireVersion => json['questionnaireVersion'] as String;
  List<int> get featureOrder => List<int>.from(json['featureOrder'] as List);
  List<String> get labels => List<String>.from(json['outputLabels'] as List);
  double get yesValue => (json['yesValue'] as num).toDouble();
  double get noValue => (json['noValue'] as num).toDouble();
  List<Map<String, dynamic>> get validationVectors =>
      (json['validationVectors'] as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
  factory AIModelMetadata.fromMap(Map<String, dynamic> d) {
    try {
      final m = AIModelMetadata._(Map.unmodifiable(d));
      bool shape(Object? value, List<int> expected) =>
          value is List &&
          value.length == expected.length &&
          List.generate(
            expected.length,
            (i) => value[i] == expected[i],
          ).every((v) => v);
      if (d['enabled'] != true ||
          m.name.isEmpty ||
          m.version.isEmpty ||
          m.metadataVersion.isEmpty ||
          m.name.length > 120 ||
          m.version.length > 80 ||
          m.metadataVersion.length > 80 ||
          m.questionnaireVersion != ScreeningQuestions.version ||
          d['inputType'] != 'float32' ||
          d['outputType'] != 'float32' ||
          !shape(d['inputShape'], [1, 40]) ||
          !shape(d['outputShape'], [1, 4]) ||
          d['outputInterpretation'] != 'probabilities' ||
          d['decisionRule'] != 'unique-argmax' ||
          m.labels.length != 4 ||
          m.labels.toSet().length != 4 ||
          !m.labels.toSet().containsAll(severityLabels) ||
          m.featureOrder.length != 40 ||
          m.featureOrder.toSet().length != 40 ||
          m.featureOrder.any((n) => n < 1 || n > 40) ||
          !m.yesValue.isFinite ||
          !m.noValue.isFinite ||
          m.yesValue.abs() > 3.4028234e38 ||
          m.noValue.abs() > 3.4028234e38 ||
          m.yesValue == m.noValue) {
        throw const ModelConfigurationException();
      }
      final texts = List<String>.from(d['questionTexts'] as List);
      final vectors = m.validationVectors;
      if (vectors.isEmpty || vectors.length > 20) {
        throw const ModelConfigurationException();
      }
      for (final vector in vectors) {
        final input = List<num>.from(vector['input'] as List);
        final output = List<num>.from(vector['output'] as List);
        final tolerance = vector['tolerance'] as num;
        if (input.length != 40 ||
            output.length != 4 ||
            input.any(
              (v) => !v.isFinite || (v != m.yesValue && v != m.noValue),
            ) ||
            output.any((v) => !v.isFinite || v < 0 || v > 1) ||
            (output.fold<num>(0, (a, b) => a + b) - 1).abs() > .001 ||
            !tolerance.isFinite ||
            tolerance <= 0 ||
            tolerance > .001) {
          throw const ModelConfigurationException();
        }
        final largest = output.reduce((a, b) => a > b ? a : b);
        if (output.where((v) => v == largest).length != 1 ||
            vector['expectedClass'] != m.labels[output.indexOf(largest)]) {
          throw const ModelConfigurationException();
        }
      }
      if (texts.length != 40 ||
          List.generate(
            40,
            (i) =>
                texts[i] != ScreeningQuestions.all[m.featureOrder[i] - 1].text,
          ).any((v) => v)) {
        throw const ModelConfigurationException();
      }
      return m;
    } catch (_) {
      throw const ModelConfigurationException();
    }
  }
}
