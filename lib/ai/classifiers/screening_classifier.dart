import '../../models/screening_session.dart';
import '../models/ml_screening_result.dart';

abstract interface class ScreeningClassifier {
  Future<MLScreeningResult> classify(ScreeningSession session);
}
