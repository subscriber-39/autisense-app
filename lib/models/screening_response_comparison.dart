import '../data/screening_questions.dart';
import 'screening_question.dart';
import 'screening_session.dart';

enum ResponseChangeStatus {
  improved('Positive response change'),
  persistent('Persistent concern'),
  newConcern('Newly reported concern'),
  unchanged('Unchanged without concern');

  const ResponseChangeStatus(this.label);
  final String label;
}

class QuestionResponseComparison {
  const QuestionResponseComparison({
    required this.question,
    required this.previous,
    required this.current,
    required this.status,
  });
  final ScreeningQuestion question;
  final bool previous, current;
  final ResponseChangeStatus status;
}

class DomainResponseComparison {
  const DomainResponseComparison(this.domain, this.questions);
  final ScreeningDomain domain;
  final List<QuestionResponseComparison> questions;
  int get originalScore => questions
      .where((item) => item.previous == item.question.riskResponse)
      .length;
  int get currentScore => questions
      .where((item) => item.current == item.question.riskResponse)
      .length;
  int count(ResponseChangeStatus status) =>
      questions.where((item) => item.status == status).length;
}

class ScreeningResponseComparison {
  const ScreeningResponseComparison(this.original, this.current, this.domains);
  final ScreeningSession original, current;
  final List<DomainResponseComparison> domains;
  int count(ResponseChangeStatus status) =>
      domains.fold(0, (sum, domain) => sum + domain.count(status));
  int get remainingConcerns =>
      domains.fold(0, (sum, domain) => sum + domain.currentScore);

  static ScreeningResponseComparison? create(
    ScreeningSession original,
    ScreeningSession current,
  ) {
    if (!_valid(original) ||
        !_valid(current) ||
        original.parentId != current.parentId ||
        original.childId != current.childId ||
        original.questionnaireVersion != current.questionnaireVersion) {
      return null;
    }
    final before = {
      for (final answer in original.answers) answer.questionNumber: answer,
    };
    final after = {
      for (final answer in current.answers) answer.questionNumber: answer,
    };
    return ScreeningResponseComparison(original, current, [
      for (final domain in ScreeningDomain.values)
        DomainResponseComparison(domain, [
          for (final question in ScreeningQuestions.all)
            if (question.domain == domain)
              _compare(
                question,
                before[question.number]!,
                after[question.number]!,
              ),
        ]),
    ]);
  }

  static bool _valid(ScreeningSession session) {
    if (!session.isComplete ||
        session.completedAt == null ||
        session.questionnaireVersion != ScreeningQuestions.version ||
        session.answers.length != ScreeningQuestions.count) {
      return false;
    }
    final answers = {
      for (final answer in session.answers) answer.questionNumber: answer,
    };
    return answers.length == ScreeningQuestions.count &&
        ScreeningQuestions.all.every((question) {
          final answer = answers[question.number];
          return answer != null &&
              answer.domain == question.domain &&
              answer.questionText == question.text;
        });
  }

  static QuestionResponseComparison _compare(
    ScreeningQuestion question,
    ScreeningAnswer previous,
    ScreeningAnswer current,
  ) {
    final beforeConcern = previous.response == question.riskResponse;
    final currentConcern = current.response == question.riskResponse;
    final status = switch ((beforeConcern, currentConcern)) {
      (true, false) => ResponseChangeStatus.improved,
      (true, true) => ResponseChangeStatus.persistent,
      (false, true) => ResponseChangeStatus.newConcern,
      (false, false) => ResponseChangeStatus.unchanged,
    };
    return QuestionResponseComparison(
      question: question,
      previous: previous.response,
      current: current.response,
      status: status,
    );
  }
}
