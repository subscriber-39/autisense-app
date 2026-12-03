import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../services/screening_dates.dart';

import '../../ai/models/ml_screening_result.dart';
import '../../ai/services/ml_result_controller.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../models/screening_session.dart';
import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../combined_result/combined_result_screen.dart';
import '../../ai/models/questionnaire_result_contract.dart';
import 'project_rubric_screen.dart';
import '../../support/services/personalized_activity_routine.dart';
import '../progress/screening_progress_comparison.dart';

class MLResultScreen extends StatefulWidget {
  const MLResultScreen({
    super.key,
    required this.session,
    required this.childName,
  });
  final ScreeningSession session;
  final String childName;
  @override
  State<MLResultScreen> createState() => _MLResultScreenState();
}

class _MLResultScreenState extends State<MLResultScreen> {
  MLResultController? controller;
  Future<MLScreeningResult?>? baselineResult;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (controller == null &&
        PersonalizedRoutine.isAssessmentSessionId(widget.session.sessionId)) {
      baselineResult = _loadBaseline(state);
    }
    controller ??= MLResultController(
      session: widget.session,
      store: state.store,
      inference: state.aiInference,
      onReady: () {
        if (QuestionnaireResults.accepts(widget.session)) {
          state.screeningResultReady(widget.session);
        }
      },
      isAuthorized: () =>
          state.user?.uid == widget.session.parentId &&
          (!QuestionnaireResults.accepts(widget.session) ||
              state.selectedChild?.id == widget.session.childId),
    )..run();
  }

  Future<MLScreeningResult?> _loadBaseline(AppState state) async {
    final session = widget.session;
    try {
      var id = PersonalizedRoutine.assessmentBaselineId(session.sessionId);
      if (id == null || session.sessionId.startsWith('postcycle~v_')) {
        final routines = await state.personalizedRoutines.load(
          '${session.parentId}/${session.childId}',
        );
        id =
            routines
                    .where(
                      (r) => r.assessmentSessionIds.contains(session.sessionId),
                    )
                    .firstOrNull
                    ?.snapshot['baselineSessionId']
                as String?;
      }
      if (!mounted ||
          state.user?.uid != session.parentId ||
          state.selectedChild?.id != session.childId ||
          id == null) {
        return null;
      }
      final baseline = state.sessionById(id);
      if (baseline == null ||
          !baseline.isComplete ||
          baseline.parentId != session.parentId ||
          baseline.childId != session.childId ||
          baseline.questionnaireVersion != session.questionnaireVersion) {
        return null;
      }
      final result = await state.store
          .loadMLResult(baseline)
          .timeout(state.writeTimeout);
      return result != null &&
              result.isDomainML &&
              result.sessionId == baseline.sessionId &&
              result.parentId == baseline.parentId &&
              result.childId == baseline.childId &&
              result.questionnaireVersion == baseline.questionnaireVersion
          ? result
          : null;
    } catch (_) {
      // The current result remains readable when its comparison is unavailable.
      return null;
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller!,
    builder: (context, _) {
      final c = controller!;
      return Scaffold(
        appBar: AppBar(title: const AppText('Screening results')),
        body: SafeArea(
          child: ScreenContent(
            children: [
              AppText(
                widget.childName,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              AppText(
                ScreeningDates.display(
                  widget.session,
                  locale: Localizations.localeOf(context).toLanguageTag(),
                ),
              ),
              const SizedBox(height: 16),
              if (c.busy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
                AppText(switch (c.status) {
                  MLResultStatus.analyzing => 'Analyzing answers on-device…',
                  MLResultStatus.saving => 'Saving questionnaire result…',
                  _ => 'Loading questionnaire result…',
                }),
              ],
              if (c.status == MLResultStatus.ready && c.result != null)
                MLResultDetails(result: c.result!),
              if (c.status == MLResultStatus.ready &&
                  c.result != null &&
                  baselineResult != null)
                FutureBuilder<MLScreeningResult?>(
                  future: baselineResult,
                  builder: (context, snapshot) {
                    final baseline = snapshot.data;
                    if (baseline == null) return const SizedBox.shrink();
                    final current = c.result!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppText(
                          'Original screening compared with this assessment',
                        ),
                        for (final item in current.domains.entries)
                          if (baseline.domains[item.key] case final previous?)
                            AppText(
                              '${item.key.name}: ${previous.riskScore}/10 → ${item.value.riskScore}/10',
                            ),
                        const AppText(
                          'Score changes do not establish clinical improvement.',
                        ),
                      ],
                    );
                  },
                ),
              if (c.message != null)
                InfoCard(
                  title: 'Saved screening',
                  message: c.status == MLResultStatus.unavailable
                      ? 'A result summary is not available for this screening. Your answers remain saved in history.'
                      : 'We could not load this result. Please try again. Your answers remain saved.',
                  child: TextButton(
                    onPressed: c.busy ? null : c.run,
                    child: const AppText('Retry'),
                  ),
                ),
              const SizedBox(height: 16),
              if (QuestionnaireResults.accepts(widget.session))
                const AppText(ProjectRubricScreen.disclaimer)
              else
                const InfoCard(
                  title: 'Clinical disclaimer',
                  message: AppStrings.disclaimer,
                ),
              if (!QuestionnaireResults.accepts(widget.session))
                const AppText('This is a screening result, not a diagnosis.'),
              const SizedBox(height: 16),
              if (c.status == MLResultStatus.ready &&
                  c.result?.isDomainML == true)
                PrimaryButton(
                  label: c.result!.referralRecommended
                      ? 'View Referral Options'
                      : 'View Progress',
                  onPressed: () async {
                    if (c.result!.referralRecommended) {
                      Navigator.pop(context, 3);
                    } else if (PersonalizedRoutine.isAssessmentSessionId(
                      widget.session.sessionId,
                    )) {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ScreeningProgressComparisonScreen(
                            assessment: widget.session,
                          ),
                        ),
                      );
                    } else {
                      Navigator.pop(context, 2);
                    }
                  },
                )
              else if (!c.busy && !QuestionnaireResults.accepts(widget.session))
                PrimaryButton(
                  label: 'Continue',
                  onPressed: () async {
                    final destination = await Navigator.push<int>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CombinedResultScreen(
                          childName: widget.childName,
                          result: c.status == MLResultStatus.ready
                              ? c.result
                              : null,
                        ),
                      ),
                    );
                    if (context.mounted && destination != null) {
                      Navigator.pop(context, destination);
                    }
                  },
                ),
              TextButton(
                onPressed: () => Navigator.pop(context, 0),
                child: const AppText('Return Home'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class MLResultDetails extends StatelessWidget {
  const MLResultDetails({super.key, required this.result});
  final MLScreeningResult result;
  @override
  Widget build(BuildContext context) => result.isDomainML
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in result.domains.entries)
              InfoCard(
                title:
                    '${entry.key.name[0].toUpperCase()}${entry.key.name.substring(1)}',
                message: entry.value.predictedClass,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${entry.value.riskScore}/10'),
                    const SizedBox(height: 10),
                    Semantics(
                      label: context.tr(
                        '${entry.key.name[0].toUpperCase()}${entry.key.name.substring(1)}',
                      ),
                      value: '${entry.value.riskScore}/10',
                      excludeSemantics: true,
                      child: LinearProgressIndicator(
                        key: ValueKey('domain-score-${entry.key.name}'),
                        // A visual score scale, never a diagnostic probability.
                        value: entry.value.riskScore / 10,
                        minHeight: 8,
                        trackGap: 0,
                        stopIndicatorRadius: 0,
                        borderRadius: BorderRadius.circular(8),
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        color: switch (entry.value.predictedClass) {
                          'Low' => AppColors.success,
                          'Mild' => AppColors.warning,
                          'Moderate' => AppColors.orange,
                          'Severe' => AppColors.danger,
                          _ => Theme.of(context).colorScheme.primary,
                        },
                      ),
                    ),
                  ],
                ),
              ),
            if (result.referralRecommended)
              const InfoCard(
                title: 'Referral recommended',
                message: 'Discuss these screening results with a qualified professional.',
              ),
          ],
        )
      : InfoCard(
          title: result.isDevelopmentResult
              ? 'Saved screening'
              : result.predictedSeverity,
          message: result.isDevelopmentResult
              ? 'This screening used an earlier questionnaire. Your saved answers remain in history.'
              : 'Screening can support awareness and next-step guidance. Discuss any concerns with a qualified professional.',
        );
}
