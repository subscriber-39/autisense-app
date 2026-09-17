import '../../data/screening_questions.dart';
import '../../models/screening_question.dart';

/// Historical proposed [1,10] handoff, retained for old contract fixtures.
/// The active supplied [1,11] contract is DomainModels; this flag is not its gate.
class DomainModelContract {
  const DomainModelContract._(this.domain, this.metadata);
  final ScreeningDomain domain;
  final Map<String, Object?> metadata;
  static const inferenceEnabled = false;
  static String assetPath(ScreeningDomain domain) =>
      'assets/models/${domain.name}_model.tflite';
  static String metadataPath(ScreeningDomain domain) =>
      'assets/models/${domain.name}_model.json';
  static List<String> featureIds(ScreeningDomain domain) => ScreeningQuestions
      .all
      .where((q) => q.domain == domain)
      .map((q) => q.id)
      .toList();

  factory DomainModelContract.fromMap(
    ScreeningDomain domain,
    Map<String, Object?> data,
  ) {
    bool shape(Object? value, List<int> expected) =>
        value is List &&
        value.length == expected.length &&
        List.generate(
          expected.length,
          (i) => value[i] == expected[i],
        ).every((v) => v);
    bool text(String key) =>
        data[key] is String && (data[key] as String).trim().isNotEmpty;
    final features = data['featureOrder'];
    final classes = data['classIndexOrder'];
    final vectors = data['validationVectors'];
    if (data['questionnaireVersion'] != ScreeningQuestions.version ||
        data['domain'] != domain.name ||
        !text('modelVersion') ||
        !shape(data['inputShape'], [1, 10]) ||
        !text('inputType') ||
        !shape(data['outputShape'], [1, 4]) ||
        !text('outputType') ||
        features is! List ||
        features.length != 10 ||
        features.toSet().length != 10 ||
        !features.toSet().containsAll(featureIds(domain)) ||
        classes is! List ||
        classes.length != 4 ||
        classes.toSet().length != 4 ||
        !classes.toSet().containsAll(['Low', 'Mild', 'Moderate', 'Severe']) ||
        !['logits', 'probabilities'].contains(data['outputInterpretation']) ||
        data['encoding'] is! Map ||
        (data['encoding'] as Map).isEmpty ||
        data['normalization'] is! Map ||
        (data['normalization'] as Map).isEmpty ||
        !text('missingValueBehavior') ||
        vectors is! List ||
        vectors.isEmpty) {
      throw const FormatException(
        'Incomplete or incompatible ten-question domain model contract',
      );
    }
    for (final vector in vectors) {
      if (vector is! Map ||
          vector['input'] is! List ||
          vector['output'] is! List ||
          (vector['input'] as List).length != 10 ||
          (vector['output'] as List).length != 4 ||
          !(vector['input'] as List).every((v) => v is num && v.isFinite) ||
          !(vector['output'] as List).every((v) => v is num && v.isFinite) ||
          !classes.contains(vector['expectedClass'])) {
        throw const FormatException(
          'Provider input/output/class validation vectors are required',
        );
      }
    }
    return DomainModelContract._(domain, Map.unmodifiable(data));
  }
}

/// Unimplemented extension point for a future approved non-image assessment.
/// No camera, image bytes, landmarks, or profile-photo parameter is accepted.
abstract interface class NonImageSecondaryScreeningSignal {
  String get approvedProtocolVersion;
  Future<Map<String, num>> evaluate(Map<String, num> questionnaireFeatures);
}
