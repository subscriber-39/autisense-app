import '../../data/screening_questions.dart';
import '../../models/screening_question.dart';
import '../../models/screening_session.dart';
import '../../services/project_screening_rubric.dart';
import 'ai_errors.dart';

/// Application contract identifier, not a fabricated provider model version.
abstract final class DomainModels {
  static const sessionMethod = 'questionnaire-ml-v1';
  static const resultMethod = 'questionnaire_ml';
  static const labels = ['Low', 'Mild', 'Moderate', 'Severe'];
  static const tolerance = 1e-5;
  static const hashes = {
    ScreeningDomain.social:
        '251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f',
    ScreeningDomain.speech:
        '734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321',
    ScreeningDomain.cognitive:
        'fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124',
    ScreeningDomain.motor:
        '63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312',
  };
  static String path(ScreeningDomain domain) =>
      'assets/models/ml/${domain.name}_xgboost.tflite';
  static bool accepts(ScreeningSession session) =>
      session.isComplete &&
      session.questionnaireVersion == ScreeningQuestions.version &&
      session.classifierVersion == sessionMethod;

  static Map<ScreeningDomain, List<double>> features(ScreeningSession session) {
    if (!accepts(session)) throw const ModelConfigurationException();
    final scores = ProjectScreeningRubric.score(session).scores;
    final answers = {
      for (final a in session.answers) a.questionNumber: a.response,
    };
    return {
      for (final domain in ScreeningDomain.values)
        domain: [
          // RAW responses. Only the appended score applies reverse scoring.
          for (final q in ScreeningQuestions.all.where(
            (q) => q.domain == domain,
          ))
            answers[q.number]! ? 1.0 : 0.0,
          scores[domain]!.toDouble(),
        ],
    };
  }
}

class DomainPrediction {
  const DomainPrediction({
    required this.domain,
    required this.riskScore,
    required this.predictedClass,
    required this.modelArtifactHash,
  });
  final ScreeningDomain domain;
  final int riskScore;
  final String predictedClass, modelArtifactHash;
  Map<String, dynamic> toMap() => {
    'riskScore': riskScore,
    'predictedClass': predictedClass,
    'modelArtifactHash': modelArtifactHash,
    'inferenceStatus': 'success',
  };
  factory DomainPrediction.fromMap(
    ScreeningDomain domain,
    Map<String, dynamic> data,
  ) {
    if (data['riskScore'] is! int ||
        (data['riskScore'] as int) < 0 ||
        (data['riskScore'] as int) > 10 ||
        !DomainModels.labels.contains(data['predictedClass']) ||
        data['modelArtifactHash'] is! String ||
        !RegExp(r'^[a-f0-9]{64}$')
            .hasMatch(data['modelArtifactHash'] as String) ||
        data['inferenceStatus'] != 'success') {
      throw const ModelConfigurationException();
    }
    return DomainPrediction(
      domain: domain,
      riskScore: data['riskScore'] as int,
      predictedClass: data['predictedClass'] as String,
      modelArtifactHash: data['modelArtifactHash'] as String,
    );
  }
}
