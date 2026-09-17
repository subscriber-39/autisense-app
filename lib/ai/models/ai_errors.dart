sealed class AIException implements Exception {
  const AIException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ModelNotFoundException extends AIException {
  const ModelNotFoundException()
    : super('Questionnaire AI model is not available in this build.');
}

class ModelConfigurationException extends AIException {
  const ModelConfigurationException()
    : super(
        'The questionnaire model configuration is incompatible. Please contact support.',
      );
}

class ModelInferenceException extends AIException {
  const ModelInferenceException()
    : super(
        'Questionnaire analysis could not finish. Please retry. Your answers are saved.',
      );
}
