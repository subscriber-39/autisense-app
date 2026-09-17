import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/core/client_review.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/assessment_service.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/ai/app_ai_config.dart';
import 'package:autism_care_app/ai/models/ai_errors.dart';

import 'phase_three_ai_test.dart' show StubClassifier, completeSession;

void main() {
  test('Review build blocks explicit development health shortcuts', () async {
    if (!clientReviewBuild) return;
    expect(supportDevelopmentEnabled, false);
    expect(
      const AssessmentPolicyEnvironment(
        debugBuild: true,
        mode: 'development',
        allowExamples: true,
      ).developmentThresholdsEnabled,
      false,
    );
    await expectLater(
      AIInferenceService(
        config: const AppAIConfig(allowDevelopmentMLFallback: true),
        classifier: StubClassifier(failure: const ModelNotFoundException()),
      ).classify(completeSession()),
      throwsA(isA<ModelNotFoundException>()),
    );
  });
}
