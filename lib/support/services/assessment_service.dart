import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import '../models/support_models.dart';
import '../../core/client_review.dart';

enum AssessmentOutcome { improved, stable, noImprovement }

/// Independent of placeholder-content access. Client-review is the safe default,
/// including debug APKs; profile/release can never activate example thresholds.
class AssessmentPolicyEnvironment {
  const AssessmentPolicyEnvironment({
    this.debugBuild = kDebugMode,
    this.mode = const String.fromEnvironment(
      'AUTISENSE_ASSESSMENT_MODE',
      defaultValue: 'client-review',
    ),
    this.allowExamples = const bool.fromEnvironment(
      'ALLOW_DEVELOPMENT_ASSESSMENT_THRESHOLDS',
    ),
  });
  final bool debugBuild, allowExamples;
  final String mode;
  bool get developmentThresholdsEnabled =>
      !clientReviewBuild &&
      debugBuild &&
      mode == 'development' &&
      allowExamples;
}

class AssessmentComparison {
  const AssessmentComparison(this.previous, this.current);
  final BehavioralAssessment? previous;
  final BehavioralAssessment current;
  int? get delta => previous?.version == current.version
      ? current.total - previous!.total
      : null;
  double? get percent => delta == null || previous!.total == 0
      ? null
      : 100 * delta! / previous!.total;
}

class AssessmentOutcomeClassifier {
  const AssessmentOutcomeClassifier({
    this.improvedMinPercent,
    this.stableMinPercent,
    this.version,
  });
  final double? improvedMinPercent, stableMinPercent;
  final String? version;
  bool get configured =>
      version != null &&
      version!.isNotEmpty &&
      improvedMinPercent != null &&
      stableMinPercent != null &&
      improvedMinPercent!.isFinite &&
      stableMinPercent!.isFinite &&
      improvedMinPercent! > stableMinPercent!;
  AssessmentOutcome? classify(double? percent) {
    if (!configured || percent == null || !percent.isFinite) return null;
    if (percent >= improvedMinPercent!) return AssessmentOutcome.improved;
    if (percent >= stableMinPercent!) return AssessmentOutcome.stable;
    return AssessmentOutcome.noImprovement;
  }

  static Future<AssessmentOutcomeClassifier> load({
    AssessmentPolicyEnvironment environment =
        const AssessmentPolicyEnvironment(),
  }) async {
    if (environment.developmentThresholdsEnabled) {
      return const AssessmentOutcomeClassifier(
        improvedMinPercent: 15,
        stableMinPercent: 5,
        version: 'development-assumption-v1',
      );
    }
    final d = jsonDecode(
      await rootBundle.loadString('assets/support/outcome_policy.json'),
    ) as Map;
    return fromPolicyDocument(d);
  }

  /// Development examples cannot become approved simply by flipping metadata.
  static AssessmentOutcomeClassifier fromPolicyDocument(Map d) {
    if (d['enabled'] != true || d['approvalStatus'] != 'approved') {
      return const AssessmentOutcomeClassifier();
    }
    if (d['version'] is! String ||
        (d['version'] as String).trim().isEmpty ||
        (d['version'] as String).toLowerCase().startsWith('development')) {
      return const AssessmentOutcomeClassifier();
    }
    final policy = AssessmentOutcomeClassifier(
      improvedMinPercent: (d['improvedMinPercent'] as num?)?.toDouble(),
      stableMinPercent: (d['stableMinPercent'] as num?)?.toDouble(),
      version: d['version'],
    );
    if (!policy.configured) {
      throw StateError('Assessment outcome configuration is ambiguous.');
    }
    return policy;
  }
}

class SamePhaseProgression {
  int? nextPhase(int current, AssessmentOutcome? outcome) =>
      outcome == AssessmentOutcome.improved ||
          outcome == AssessmentOutcome.stable
      ? current
      : null;
}

class AssessmentService {
  BehavioralAssessment score(
    String cycleId,
    List<int> answers,
    DateTime now, {
    String version = 'development-v1',
  }) {
    if (answers.length != 10 || answers.any((v) => v < 0 || v > 3)) {
      throw ArgumentError('Answer all 10 questions.');
    }
    return BehavioralAssessment(
      cycleId: cycleId,
      version: version,
      answers: List.unmodifiable(answers),
      createdAt: now,
    );
  }
}
