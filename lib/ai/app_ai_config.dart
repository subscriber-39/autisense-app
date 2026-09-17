import 'package:flutter/foundation.dart';

class AppAIConfig {
  const AppAIConfig({
    this.allowDevelopmentMLFallback =
        kDebugMode && const bool.fromEnvironment('ALLOW_DEVELOPMENT_ML'),
    this.questionnaireModelPath = 'assets/models/questionnaire_model.tflite',
    this.modelConfigPath = 'assets/models/model_config.json',
  });
  final bool allowDevelopmentMLFallback;
  final String questionnaireModelPath, modelConfigPath;
}
