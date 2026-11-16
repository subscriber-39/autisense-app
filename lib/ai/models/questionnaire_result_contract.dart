import '../../models/screening_session.dart';
import 'domain_models.dart';
import 'ensemble_models.dart';

/// Presentation accepts both version-locked formats, without reinterpreting
/// saved Build 7 records or falling back to its classifier for new screenings.
abstract final class QuestionnaireResults {
  static bool accepts(ScreeningSession session) =>
      DomainModels.accepts(session) || EnsembleModels.accepts(session);
}
