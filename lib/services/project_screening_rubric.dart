import '../data/screening_questions.dart';
import '../models/screening_question.dart';
import '../models/screening_session.dart';

enum ProjectBand { low, mild, moderate, severe }

class ProjectRubricResult {
  ProjectRubricResult(Map<ScreeningDomain, int> scores)
    : scores = Map.unmodifiable(scores);
  final Map<ScreeningDomain, int> scores;
  int get total => scores.values.fold(0, (a, b) => a + b);
  // The supplied overall rule only defines Severe override, not an average.
  bool get referral => scores.values.any(
    (score) => ProjectScreeningRubric.band(score) == ProjectBand.severe,
  );
}

abstract final class ProjectScreeningRubric {
  static ProjectBand band(int score) {
    if (score < 0 || score > 10) throw ArgumentError.value(score);
    return score <= 2
        ? ProjectBand.low
        : score <= 5
        ? ProjectBand.mild
        : score <= 7
        ? ProjectBand.moderate
        : ProjectBand.severe;
  }

  static ProjectRubricResult score(ScreeningSession session) {
    if (!session.isComplete ||
        session.questionnaireVersion != ScreeningQuestions.version ||
        session.answers.length != 40) {
      throw StateError('A complete current-version screening is required.');
    }
    final answers = {for (final a in session.answers) a.questionNumber: a};
    if (answers.length != 40) {
      throw StateError('All 40 unique answers are required.');
    }
    final scores = {for (final d in ScreeningDomain.values) d: 0};
    for (final q in ScreeningQuestions.all) {
      final a = answers[q.number];
      if (a == null || a.domain != q.domain || a.questionText != q.text) {
        throw StateError('Questionnaire version mismatch.');
      }
      if (a.response == q.riskResponse) {
        scores[q.domain] = scores[q.domain]! + 1;
      }
    }
    return ProjectRubricResult(scores);
  }
}
