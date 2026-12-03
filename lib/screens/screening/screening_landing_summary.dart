import 'package:flutter/material.dart';

import '../../services/screening_dates.dart';

import '../../core/l10n/app_localizations.dart';
import '../../models/screening_session.dart';
import '../../services/project_screening_rubric.dart';
import '../../state/app_state.dart';
import '../../widgets/cards/glass_card.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import 'screening_result_screen.dart';
import '../../ai/models/questionnaire_result_contract.dart';
import '../../ai/models/ml_screening_result.dart';

/// Landing-only presentation; derives labels exactly as the detail screen does.
class ScreeningLandingSummary extends StatelessWidget {
  const ScreeningLandingSummary({
    super.key,
    required this.onStart,
    this.onNavigate,
  });
  final VoidCallback onStart;
  final ValueChanged<int>? onNavigate;

  Future<void> _view(BuildContext context, ScreeningSession session) async {
    final state = AppScope.of(context);
    if (state.hasUnconfirmedSave) {
      showComingSoon(
        context,
        'Confirm the pending save before viewing a result.',
      );
      return;
    }
    final destination = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ScreeningResultScreen(
          session: session,
          childName: state.selectedChild!.fullName,
        ),
      ),
    );
    if (context.mounted && destination != null) onNavigate?.call(destination);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final child = state.selectedChild;
    final parentId = state.user?.uid;
    final completed =
        state.sessions
            .where(
              (s) =>
                  s.parentId == parentId &&
                  s.childId == child?.id &&
                  s.isComplete &&
                  !state.isScreeningSavePending(s.sessionId),
            )
            .toList()
          ..sort(ScreeningDates.compareNewest);
    final latest = completed.firstOrNull;
    ProjectRubricResult? result;
    if (latest != null) {
      try {
        result = ProjectScreeningRubric.score(latest);
      } on StateError {
        /* No guessing for old/incompatible records. */
      }
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    String titleCase(String value) =>
        '${value[0].toUpperCase()}${value.substring(1)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latest != null && QuestionnaireResults.accepts(latest))
          _SavedDomainSummary(
            key: ValueKey(
              '${latest.parentId}/${latest.childId}/${latest.sessionId}',
            ),
            session: latest,
            onView: () => _view(context, latest),
            onNavigate: onNavigate,
          )
        else if (latest != null)
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(
                  'Latest screening results',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                AppText(
                  ScreeningDates.display(
                    latest,
                    locale: Localizations.localeOf(context).toLanguageTag(),
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (result != null) ...[
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final single =
                          MediaQuery.textScalerOf(context).scale(14) > 22;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final entry in result!.scores.entries)
                            SizedBox(
                              width: single
                                  ? constraints.maxWidth
                                  : (constraints.maxWidth - 10) / 2,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppText(
                                      titleCase(entry.key.name),
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    AppText(
                                      titleCase(
                                        ProjectScreeningRubric.band(entry.value)
                                            .name,
                                      ),
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => _view(context, latest),
                    child: const AppText('View Full Result'),
                  ),
                ),
                if (result?.referral == true) ...[
                  const Divider(),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppText(
                          'Referral recommended',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: onNavigate == null ? null : () => onNavigate!(3),
                    child: const AppText('View Referral Options'),
                  ),
                ],
              ],
            ),
          ),
        PrimaryButton(
          label: state.activeSession != null
              ? 'Continue Screening'
              : latest != null
              ? 'Start New Screening'
              : 'Start Screening',
          loading: state.saving,
          onPressed:
              state.loadingSessions ||
                  state.sessionError != null ||
                  state.dataError != null
              ? null
              : onStart,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SavedDomainSummary extends StatefulWidget {
  const _SavedDomainSummary({
    super.key,
    required this.session,
    required this.onView,
    this.onNavigate,
  });
  final ScreeningSession session;
  final Future<void> Function() onView;
  final ValueChanged<int>? onNavigate;
  @override
  State<_SavedDomainSummary> createState() => _SavedDomainSummaryState();
}

class _SavedDomainSummaryState extends State<_SavedDomainSummary> {
  Future<MLScreeningResult?>? request;
  int? resultRevision;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (request == null || resultRevision != state.screeningResultRevision) {
      resultRevision = state.screeningResultRevision;
      request = state.store
          .loadMLResult(widget.session)
          .timeout(const Duration(seconds: 8));
    }
  }

  @override
  Widget build(BuildContext context) => GlassCard(
    child: FutureBuilder<MLScreeningResult?>(
      future: request,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final valid =
            result?.isDomainML == true &&
            result?.parentId == widget.session.parentId &&
            result?.childId == widget.session.childId &&
            result?.sessionId == widget.session.sessionId &&
            result?.questionnaireVersion ==
                widget.session.questionnaireVersion &&
            result?.metadataVersion == widget.session.classifierVersion;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              'Latest screening results',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              ScreeningDates.display(
                widget.session,
                locale: Localizations.localeOf(context).toLanguageTag(),
              ),
            ),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(),
              ),
            if (valid) ...[
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) => Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final entry in result!.domains.entries)
                      SizedBox(
                        width: MediaQuery.textScalerOf(context).scale(14) > 22
                            ? constraints.maxWidth
                            : (constraints.maxWidth - 10) / 2,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(
                                '${entry.key.name[0].toUpperCase()}${entry.key.name.substring(1)}',
                              ),
                              AppText(
                                entry.value.predictedClass,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (result!.referralRecommended) ...[
                const SizedBox(height: 12),
                const AppText('Referral recommended'),
                OutlinedButton(
                  onPressed: widget.onNavigate == null
                      ? null
                      : () => widget.onNavigate!(3),
                  child: const AppText('View Referral Options'),
                ),
              ],
            ] else if (snapshot.connectionState != ConnectionState.waiting)
              const AppText(
                'Your answers are saved. Open the result to finish analysis.',
              ),
            TextButton(
              onPressed: () async {
                await widget.onView();
                if (mounted) {
                  setState(() {
                    request = AppScope.of(context).store
                        .loadMLResult(widget.session)
                        .timeout(const Duration(seconds: 8));
                  });
                }
              },
              child: const AppText('View Full Result'),
            ),
          ],
        );
      },
    ),
  );
}
