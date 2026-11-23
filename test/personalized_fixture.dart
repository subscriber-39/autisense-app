import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_session.dart';

// Synthetic, never uploaded. IDs/text/encoding use the authoritative contract.
ScreeningSession personalizedFixture({
  String parent = 'p',
  String child = 'a',
  String id = 'baseline',
  Set<String> flags = const {'social_02'},
  DateTime? completed,
}) => ScreeningSession(
  sessionId: id,
  parentId: parent,
  childId: child,
  startedAt: DateTime.utc(2026, 1, 1),
  completedAt: completed ?? DateTime.utc(2026, 1, 2),
  isComplete: true,
  currentQuestionIndex: 39,
  classifierVersion: 'questionnaire-ensemble-v1',
  answers: [
    for (final q in ScreeningQuestions.all)
      ScreeningAnswer(
        questionNumber: q.number,
        domain: q.domain,
        questionText: q.text,
        response: flags.contains(q.id) ? q.riskResponse : !q.riskResponse,
        answeredAt: DateTime.utc(2026, 1, 1),
      ),
  ],
);
