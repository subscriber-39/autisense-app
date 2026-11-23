import '../../data/screening_questions.dart';
import '../../core/client_review.dart';
import '../../models/screening_session.dart';

import 'package:flutter/foundation.dart';

import '../app_ai_config.dart';
import '../classifiers/screening_classifier.dart';
import '../classifiers/ensemble_questionnaire_classifier.dart';
import '../classifiers/development_screening_classifier.dart';
import '../models/ai_errors.dart';
import '../models/ml_screening_result.dart';

class AIInferenceService {
  AIInferenceService({
    this.config = const AppAIConfig(),
    ScreeningClassifier? classifier,
  }) : classifier = classifier ?? EnsembleQuestionnaireClassifier();
  final AppAIConfig config;
  final ScreeningClassifier classifier;
  final _pending = <String, Future<MLScreeningResult>>{};
  Future<MLScreeningResult> classify(ScreeningSession session) {
    if (!session.isComplete) {
      return Future.error(const ModelConfigurationException());
    }
    final key = '${session.parentId}/${session.childId}/${session.sessionId}';
    return _pending.putIfAbsent(key, () async {
      try {
        try {
          return await classifier.classify(session);
        } on ModelNotFoundException {
          if (clientReviewBuild ||
              session.questionnaireVersion == ScreeningQuestions.version ||
              !kDebugMode ||
              !config.allowDevelopmentMLFallback) {
            rethrow;
          }
          return await DevelopmentScreeningClassifier().classify(session);
        }
      } finally {
        _pending.remove(key);
      }
    });
  }
}
