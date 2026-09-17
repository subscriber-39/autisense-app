import '../../data/screening_questions.dart';
import '../../models/screening_session.dart';
import '../models/ai_errors.dart';
import '../models/ai_model_metadata.dart';

class QuestionnairePreprocessor {
  List<List<double>> prepare(
    ScreeningSession session,
    AIModelMetadata metadata,
  ) {
    final answers = {for (final a in session.answers) a.questionNumber: a};
    if (!session.isComplete ||
        session.answers.length != 40 ||
        answers.length != 40 ||
        session.questionnaireVersion != metadata.questionnaireVersion) {
      throw const ModelConfigurationException();
    }
    return [
      metadata.featureOrder.map((number) {
        final a = answers[number], q = ScreeningQuestions.all[number - 1];
        if (a == null || a.domain != q.domain || a.questionText != q.text) {
          throw const ModelConfigurationException();
        }
        return a.response ? metadata.yesValue : metadata.noValue;
      }).toList(),
    ];
  }
}
