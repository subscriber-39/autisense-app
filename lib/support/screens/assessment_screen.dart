import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../models/support_models.dart';
import '../services/assessment_service.dart';
import '../widgets/support_scope.dart';

class AssessmentScreen extends StatefulWidget {
  const AssessmentScreen({
    super.key,
    required this.cycle,
    this.existing,
    this.isBaseline = false,
  });
  final bool isBaseline;
  final InterventionCycle cycle;
  final BehavioralAssessment? existing;
  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen> {
  late final List<int?> answers =
      widget.existing?.answers.cast<int?>().toList() ?? List.filled(10, null);
  BehavioralAssessment? saved;
  String? message;
  @override
  Widget build(BuildContext context) {
    final c = SupportScope.of(context)!;
    final recordId = widget.isBaseline ? 'baseline' : widget.cycle.cycleId;
    final result =
        saved ??
        widget.existing ??
        c.data.assessments.where((a) => a.cycleId == recordId).firstOrNull;
    final previous = c.data.assessments
        .where(
          (a) =>
              a.cycleId != recordId &&
              (result == null || a.createdAt.isBefore(result.createdAt)) &&
              a.version ==
                  (result?.version ??
                      c.content.assessmentVersion ??
                      'development-v1'),
        )
        .lastOrNull;
    final comparison = result == null
        ? null
        : AssessmentComparison(previous, result);
    final outcome = c.policy.classify(comparison?.percent);
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          widget.isBaseline ? 'Baseline reflection' : 'Post-cycle reflection',
        ),
      ),
      body: SafeArea(
        child: ScreenContent(
          children: [
            InfoCard(
              title: c.content.assessmentApproved
                  ? 'Cycle assessment'
                  : 'Assessment pending review',
              message: c.content.assessmentApproved
                  ? 'Reflect on everyday routines. Scores do not provide a medical diagnosis.'
                  : 'This assessment is awaiting review. Responses do not measure treatment progress.',
            ),
            if (result == null) ...[
              for (var i = 0; i < 10; i++)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(assessmentDomains[i ~/ 2]),
                        // No approved Urdu assessment instrument is installed.
                        Text(
                          '${i + 1}. ${c.content.questions[i]}',
                          textDirection: TextDirection.ltr,
                        ),
                        Wrap(
                          spacing: 5,
                          children: [
                            for (var value = 0; value < 4; value++)
                              ChoiceChip(
                                label: AppText(
                                  [
                                    'Not yet',
                                    'Sometimes',
                                    'Often',
                                    'Always',
                                  ][value],
                                ),
                                selected: answers[i] == value,
                                onSelected: c.busy
                                    ? null
                                    : (_) => setState(() => answers[i] = value),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (message != null) AppText(message!),
              if (c.error != null) AppText(c.error!),
              PrimaryButton(
                label: 'Save reflection',
                loading: c.busy,
                onPressed:
                    (!supportDevelopmentEnabled &&
                        !c.content.assessmentApproved)
                    ? null
                    : () async {
                        if (answers.any((a) => a == null)) {
                          setState(
                            () => message = 'Please answer all 10 questions.',
                          );
                          return;
                        }
                        final assessment = AssessmentService().score(
                          recordId,
                          answers.cast<int>(),
                          DateTime.now(),
                          version:
                              c.content.assessmentVersion ?? 'development-v1',
                        );
                        await c.action(
                          () => c.repository.assess(widget.cycle, assessment),
                        );
                        if (mounted && c.error == null) {
                          setState(() => saved = assessment);
                        }
                      },
              ),
              if ((!supportDevelopmentEnabled && !c.content.assessmentApproved))
                const AppText(
                  'This assessment is not available to complete yet. You can still view saved reflections.',
                ),
            ] else ...[
              AppText(
                'Score: ${result.total} / 30',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              for (final e in result.domains.entries)
                AppText('${e.key}: ${e.value} / 6'),
              AppText(
                'Change: ${comparison?.delta == null ? 'No comparable previous reflection' : '${comparison!.delta} points'}',
              ),
              AppText(
                'Percentage change: ${comparison?.percent == null ? 'Unavailable (no prior score or prior score is zero)' : '${comparison!.percent!.toStringAsFixed(1)}%'}',
              ),
              InfoCard(
                title:
                    !c.policy.configured ||
                        c.policy.version == 'development-assumption-v1'
                    ? 'Pending review'
                    : 'Reflection outcome',
                message: outcome == null
                    ? 'Your score is saved without an outcome label. Activity stages will not change automatically.'
                    : c.policy.version == 'development-assumption-v1'
                    ? 'Development assumption only: ${['Improved', 'Stable', 'No Improvement'][outcome.index]}. Not an SRS-confirmed or clinically validated rule.'
                    : 'Outcome: ${['Improved', 'Stable', 'No Improvement'][outcome.index]}. Scores do not establish a diagnosis. Automatic progression remains disabled.',
              ),
              if (outcome == AssessmentOutcome.noImprovement)
                const InfoCard(
                  title: 'Professional support',
                  message: 'Explore professional support on the Referral tab to discuss your concerns. A score alone does not establish a need for treatment.',
                ),
            ],
            const InfoCard(
              title: 'Clinical disclaimer',
              message: AppStrings.disclaimer,
            ),
          ],
        ),
      ),
    );
  }
}
