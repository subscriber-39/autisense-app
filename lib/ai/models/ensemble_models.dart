import '../../data/screening_questions.dart';
import '../../models/screening_question.dart';
import '../../models/screening_session.dart';
import 'ai_errors.dart';

/// Source-identical rebuilt exports, accepted on desktop and Android for every
/// binary input. This is a questionnaire classification, not a diagnosis.
abstract final class EnsembleModels {
  static const sessionMethod = 'questionnaire-ensemble-v1';
  static const resultMethod = 'questionnaire_ensemble';
  static const exportType = 'ensemble_mobile_lookup';
  // Application contract version; not a claimed training/model version.
  static const exportVersion = 'binary-q10-rebuilt-v2';
  static const labels = ['Low', 'Mild', 'Moderate', 'Severe'];
  static const tolerance = 1e-6;
  static const sourceHashes = {
    ScreeningDomain.social:
        'e4354f186d07a2ed010146083dfee96b635613c4620023eb189de50df8078331',
    ScreeningDomain.speech:
        'a6d4bc85d4ed0b678adf74a805363b922dcf6712bfcd2423d3b47e1c08fb56e0',
    ScreeningDomain.cognitive:
        '728bac02e1815f2e3e0be95e9f7e00888a75c2f28a410fe865f02b5636c994d8',
    ScreeningDomain.motor:
        'a752db6441c8b25a73db4b82f44fdeee6df24ac6161c422839ad95500ba9dabd',
  };
  static const hashes = {
    ScreeningDomain.social:
        'edd770d3edde63899ed5111f00ea7dfa311da29e7aa272c815bc878aa04102d1',
    ScreeningDomain.speech:
        '593118af7d9885c1dc9d3c552f278445428bdc6a8812e4078fddfcd0cc40f2c3',
    ScreeningDomain.cognitive:
        'db997eb0b8bbc238d4559802ffd47123b6413caf8115d4daddb13f77c615cc40',
    ScreeningDomain.motor:
        'd920461fd07c1d4ef17ecfb44f7e04478212ca2bad1cbf26e0f2de901902f7e7',
  };
  static String path(ScreeningDomain domain) =>
      'assets/models/ensemble/${domain.name}_rf_xgb_lr_ensemble_v2.tflite';
  static bool accepts(ScreeningSession session) =>
      session.isComplete &&
      session.questionnaireVersion == ScreeningQuestions.version &&
      session.classifierVersion == sessionMethod;

  static Map<ScreeningDomain, List<double>> features(ScreeningSession session) {
    if (!accepts(session)) throw const ModelConfigurationException();
    final answers = {
      for (final a in session.answers) a.questionNumber: a.response,
    };
    if (session.answers.length != 40 ||
        answers.length != 40 ||
        ScreeningQuestions.all.any((q) => !answers.containsKey(q.number))) {
      throw const ModelConfigurationException();
    }
    return {
      for (final domain in ScreeningDomain.values)
        domain: [
          for (final q in ScreeningQuestions.all.where(
            (q) => q.domain == domain,
          ))
            answers[q.number]! ? 1.0 : 0.0,
        ],
    };
  }
}
