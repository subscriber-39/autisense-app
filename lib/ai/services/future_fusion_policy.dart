/// Client baseline only. No approved DL signal exists, so no combined output
/// can be produced. Model feature/label/validation contracts remain required.
abstract final class FutureFusionPolicy {
  static const questionnaireWeight = 0.50;
  static const dlWeight = 0.50;
  static const combinedAvailable = false;
  static const status =
      'Questionnaire-only / incomplete signal. Combined AI result unavailable until all approved signals exist.';
}
