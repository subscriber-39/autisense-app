import 'package:autism_care_app/data/legacy_screening_questions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/screening_service.dart';

List<ScreeningAnswer> answers(int score) => ScreeningQuestions.all
    .map(
      (q) => ScreeningAnswer(
        questionNumber: q.number,
        domain: q.domain,
        questionText: q.text,
        response: q.number <= score,
        answeredAt: DateTime(2026, 9, 8),
      ),
    )
    .toList();
void main() {
  test('40 unique current questions, 10 in each domain', () {
    expect(ScreeningQuestions.all.length, 40);
    expect(ScreeningQuestions.all.map((q) => q.number).toSet().length, 40);
    for (final domain in ScreeningDomain.values) {
      expect(
        ScreeningQuestions.all.where((q) => q.domain == domain).length,
        10,
      );
    }
  });
  for (final pair in [
    (0, 'No ASD Indicators'),
    (7, 'No ASD Indicators'),
    (8, 'Mild'),
    (15, 'Mild'),
    (16, 'Moderate'),
    (25, 'Moderate'),
    (26, 'Severe'),
    (40, 'Severe'),
  ]) {
    test('Development threshold ${pair.$1}', () {
      final result = DevelopmentScreeningClassifier().classify(
        LegacyScreeningQuestions.all
            .map(
              (q) => ScreeningAnswer(
                questionNumber: q.number,
                domain: q.domain,
                questionText: q.text,
                response: q.number <= pair.$1,
                answeredAt: DateTime(2026),
              ),
            )
            .toList(),
      );
      expect(result.totalScore, pair.$1);
      expect(result.provisionalSeverity, pair.$2);
    });
  }
  test('Classifier rejects missing and duplicate answers', () {
    final classifier = DevelopmentScreeningClassifier();
    expect(
      () => classifier.classify(answers(1).take(39).toList()),
      throwsArgumentError,
    );
    expect(
      () => classifier.classify(List.filled(40, answers(1).first)),
      throwsArgumentError,
    );
  });
  test(
    'Completed session serialization includes result and answer timestamps',
    () {
      final date = DateTime(2026, 9, 8);
      final original = ScreeningSession(
        sessionId: 's',
        childId: 'c',
        parentId: 'p',
        startedAt: date,
        completedAt: date,
        isComplete: true,
        currentQuestionIndex: 39,
        answers: answers(8),
        totalScore: 8,
        provisionalSeverity: 'Mild',
      );
      final restored = ScreeningSession.fromMap(original.toMap());
      expect(restored.answers.length, 40);
      expect(restored.answers.first.answeredAt, date);
      expect(restored.completedAt, date);
      expect(restored.provisionalSeverity, 'Mild');
      expect(restored.questionnaireVersion, ScreeningQuestions.version);
    },
  );
  test('Completed sessions cannot be answered again', () {
    final complete = ScreeningSession(
      sessionId: 's',
      childId: 'c',
      parentId: 'p',
      startedAt: DateTime.now(),
      isComplete: true,
    );
    expect(() => ScreeningService().answer(complete, true), throwsStateError);
  });
}
