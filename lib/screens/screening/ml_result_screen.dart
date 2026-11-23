import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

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
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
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
                  onPressed: () => Navigator.pop(
                    context,
                    c.result!.referralRecommended ? 3 : 2,
                  ),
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
