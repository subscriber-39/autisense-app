import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/screening_session.dart';
import '../../services/firestore_service.dart';
import '../models/ai_errors.dart';
import '../models/ml_screening_result.dart';
import 'ai_inference_service.dart';
import '../models/questionnaire_result_contract.dart';

enum MLResultStatus { loading, analyzing, saving, ready, unavailable, failed }

class MLResultController extends ChangeNotifier {
  MLResultController({
    required this.session,
    required this.store,
    required this.inference,
    required this.isAuthorized,
    this.onReady,
    this.timeout = const Duration(seconds: 20),
  });
  final ScreeningSession session;
  final FirestoreService store;
  final AIInferenceService inference;
  final bool Function() isAuthorized;
  final VoidCallback? onReady;
  final Duration timeout;
  MLResultStatus status = MLResultStatus.loading;
  MLScreeningResult? result;
  String? message;
  bool _running = false, _disposed = false;
  bool get busy => _running;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  bool get _active => !_disposed && isAuthorized();
  Future<void> run() async {
    if (_running || !_active) return;
    _running = true;
    status = MLResultStatus.loading;
    message = null;
    _emit();
    try {
      debugPrint('[ai] Loading saved questionnaire result');
      final existing = await store.loadMLResult(session).timeout(timeout);
      if (!_active) return;
      if (existing != null) {
        if (existing.parentId != session.parentId ||
            existing.childId != session.childId ||
            existing.sessionId != session.sessionId) {
          throw const ModelConfigurationException();
        }
        if (QuestionnaireResults.accepts(session) &&
            (!existing.isDomainML ||
                existing.questionnaireVersion != session.questionnaireVersion ||
                existing.metadataVersion != session.classifierVersion)) {
          throw const ModelConfigurationException();
        }
        result = existing;
      } else {
        // Retain successful local inference across a failed/unconfirmed save.
        if (result == null) {
          status = MLResultStatus.analyzing;
          _emit();
          debugPrint('[ai] Questionnaire analysis begin');
          final inferred = await inference.classify(session).timeout(timeout);
          if (!_active) return;
          if (inferred.parentId != session.parentId ||
              inferred.childId != session.childId ||
              inferred.sessionId != session.sessionId ||
              (QuestionnaireResults.accepts(session) &&
                  (!inferred.isDomainML ||
                      inferred.questionnaireVersion !=
                          session.questionnaireVersion ||
                      inferred.metadataVersion != session.classifierVersion))) {
            throw const ModelConfigurationException();
          }
          result = inferred;
        }
        if (!_active) return;
        status = MLResultStatus.saving;
        _emit();
        await store.saveMLResult(result!).timeout(timeout);
      }
      if (!_active) return;
      status = MLResultStatus.ready;
      onReady?.call();
      debugPrint('[ai] Questionnaire result ready');
    } on ModelNotFoundException catch (e) {
      status = MLResultStatus.unavailable;
      message = e.message;
    } on AIException catch (e) {
      status = MLResultStatus.failed;
      message = e.message;
    } on TimeoutException {
      status = MLResultStatus.failed;
      message = 'Analysis or saving took too long. Your answers are saved. Please retry.';
    } catch (e) {
      debugPrint('[ai] Result operation failed (${e.runtimeType})');
      status = MLResultStatus.failed;
      message = 'The result could not be loaded or saved. Check your connection and retry.';
    } finally {
      _running = false;
      if (_active) _emit();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
