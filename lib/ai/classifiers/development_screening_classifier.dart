import '../../models/screening_session.dart';
import '../../services/screening_service.dart' as legacy;
import '../models/ml_screening_result.dart';
import 'screening_classifier.dart';

class DevelopmentScreeningClassifier implements ScreeningClassifier {
  @override
  Future<MLScreeningResult> classify(ScreeningSession session) async {
    final result = legacy.DevelopmentScreeningClassifier().classify(
      session.answers,
    );
    return MLScreeningResult(
      sessionId: session.sessionId,
      childId: session.childId,
      parentId: session.parentId,
      modelName: 'Development placeholder classifier',
      modelVersion: 'development-v1',
      predictedSeverity: result.provisionalSeverity,
      developmentScore: result.totalScore,
      createdAt: DateTime.now(),
      isDevelopmentResult: true,
      questionnaireVersion: session.questionnaireVersion,
      metadataVersion: 'development-v1',
    );
  }
}
