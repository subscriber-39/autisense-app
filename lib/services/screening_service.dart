import 'package:flutter/foundation.dart';

import '../data/screening_questions.dart';
import '../data/legacy_screening_questions.dart';
import '../models/screening_session.dart';
import 'project_screening_rubric.dart';

class ScreeningResult {
  const ScreeningResult(this.totalScore, this.provisionalSeverity);
  final int totalScore;
  final String provisionalSeverity;
}

abstract interface class ScreeningClassifier {
  ScreeningResult classify(List<ScreeningAnswer> answers);
}

class DevelopmentScreeningClassifier implements ScreeningClassifier {
  static const notice =
      'Development placeholder scoring — not the final ML model.';
  @override
  ScreeningResult classify(List<ScreeningAnswer> answers) {
    if (answers.length != 40 ||
        answers.map((a) => a.questionNumber).toSet().length != 40) {
      throw ArgumentError('All 40 unique answers are required.');
    }
    var score = 0;
    for (final answer in answers) {
      if (answer.questionNumber < 1 || answer.questionNumber > 40) {
        throw ArgumentError('Invalid question number');
      }
      final question = LegacyScreeningQuestions.all[answer.questionNumber - 1];
      if (answer.domain != question.domain ||
          answer.questionText != question.text) {
        throw ArgumentError('Question version mismatch');
      }
      if (answer.response == question.riskResponse) score++;
    }
    return ScreeningResult(
      score,
      score < 8
          ? 'No ASD Indicators'
          : score < 16
          ? 'Mild'
          : score < 26
          ? 'Moderate'
          : 'Severe',
    );
  }
}

class ScreeningService {
  ScreeningService({
    ScreeningClassifier? classifier,
    bool allowDevelopmentScoring = false,
  }) : classifier =
           classifier ??
           (kDebugMode && allowDevelopmentScoring
               ? DevelopmentScreeningClassifier()
               : null);
  final ScreeningClassifier? classifier;
  ScreeningSession answer(
    ScreeningSession session,
    bool response, {
    DateTime? now,
  }) {
    if (session.isComplete ||
        session.questionnaireVersion != ScreeningQuestions.version ||
        session.currentQuestionIndex < 0 ||
        session.currentQuestionIndex >= 40) {
      throw StateError('This session cannot be edited.');
    }
    final question = ScreeningQuestions.all[session.currentQuestionIndex];
    final answers = [
      ...session.answers.where((a) => a.questionNumber != question.number),
      ScreeningAnswer(
        questionNumber: question.number,
        domain: question.domain,
        questionText: question.text,
        response: response,
        answeredAt: now ?? DateTime.now(),
      ),
    ]..sort((a, b) => a.questionNumber.compareTo(b.questionNumber));
    final next = session.copyWith(
      answers: answers,
      currentQuestionIndex: (session.currentQuestionIndex + 1).clamp(0, 39),
    );
    if (answers.length == 40 && session.currentQuestionIndex == 39) {
      ProjectScreeningRubric.score(next.copyWith(isComplete: true));
      // New sessions retain answers; the exact project rubric is derived separately.
      return next.copyWith(
        isComplete: true,
        completedAt: now ?? DateTime.now(),
        classifierVersion: session.classifierVersion,
      );
    }
    return next;
  }
}
