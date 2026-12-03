import 'package:flutter/material.dart';

import '../../ai/models/ml_screening_result.dart';
import '../../core/constants/app_strings.dart';
import '../../core/l10n/app_localizations.dart';
import '../../data/screening_questions.dart';
import '../../models/screening_question.dart';
import '../../models/screening_session.dart';
import '../../state/app_state.dart';
import '../../support/screens/personalized_routine_screen.dart';
import '../../support/services/client_activity_catalog.dart';
import '../../support/services/personalized_activity_routine.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';

enum ResponseChangeStatus {
  improved('Positive response change'),
  persistent('Persistent concern'),
  newConcern('Newly reported concern'),
  unchanged('Unchanged without concern');

  const ResponseChangeStatus(this.label);
  final String label;
}

class QuestionResponseComparison {
  const QuestionResponseComparison({
    required this.question,
    required this.previous,
    required this.current,
    required this.status,
  });
  final ScreeningQuestion question;
  final bool previous, current;
  final ResponseChangeStatus status;
}

class DomainResponseComparison {
  const DomainResponseComparison(this.domain, this.questions);
  final ScreeningDomain domain;
  final List<QuestionResponseComparison> questions;
  int get originalScore => questions
      .where((item) => item.previous == item.question.riskResponse)
      .length;
  int get currentScore => questions
      .where((item) => item.current == item.question.riskResponse)
      .length;
  int count(ResponseChangeStatus status) =>
      questions.where((item) => item.status == status).length;
}

class ScreeningResponseComparison {
  const ScreeningResponseComparison(this.original, this.current, this.domains);
  final ScreeningSession original, current;
  final List<DomainResponseComparison> domains;
  int count(ResponseChangeStatus status) =>
      domains.fold(0, (sum, domain) => sum + domain.count(status));
  int get remainingConcerns =>
      domains.fold(0, (sum, domain) => sum + domain.currentScore);

  static ScreeningResponseComparison? create(
    ScreeningSession original,
    ScreeningSession current,
  ) {
    if (!_valid(original) ||
        !_valid(current) ||
        original.parentId != current.parentId ||
        original.childId != current.childId ||
        original.questionnaireVersion != current.questionnaireVersion) {
      return null;
    }
    final before = {
      for (final answer in original.answers) answer.questionNumber: answer,
    };
    final after = {
      for (final answer in current.answers) answer.questionNumber: answer,
    };
    return ScreeningResponseComparison(original, current, [
      for (final domain in ScreeningDomain.values)
        DomainResponseComparison(domain, [
          for (final question in ScreeningQuestions.all)
            if (question.domain == domain)
              _compare(
                question,
                before[question.number]!,
                after[question.number]!,
              ),
        ]),
    ]);
  }

  static bool _valid(ScreeningSession session) {
    if (!session.isComplete ||
        session.completedAt == null ||
        session.questionnaireVersion != ScreeningQuestions.version ||
        session.answers.length != ScreeningQuestions.count) {
      return false;
    }
    final answers = {
      for (final answer in session.answers) answer.questionNumber: answer,
    };
    return answers.length == ScreeningQuestions.count &&
        ScreeningQuestions.all.every((question) {
          final answer = answers[question.number];
          return answer != null &&
              answer.domain == question.domain &&
              answer.questionText == question.text;
        });
  }

  static QuestionResponseComparison _compare(
    ScreeningQuestion question,
    ScreeningAnswer previous,
    ScreeningAnswer current,
  ) {
    final beforeConcern = previous.response == question.riskResponse;
    final currentConcern = current.response == question.riskResponse;
    final status = switch ((beforeConcern, currentConcern)) {
      (true, false) => ResponseChangeStatus.improved,
      (true, true) => ResponseChangeStatus.persistent,
      (false, true) => ResponseChangeStatus.newConcern,
      (false, false) => ResponseChangeStatus.unchanged,
    };
    return QuestionResponseComparison(
      question: question,
      previous: previous.response,
      current: current.response,
      status: status,
    );
  }
}

class ScreeningProgressComparisonScreen extends StatefulWidget {
  const ScreeningProgressComparisonScreen({
    super.key,
    required this.assessment,
  });
  final ScreeningSession assessment;

  @override
  State<ScreeningProgressComparisonScreen> createState() =>
      _ScreeningProgressComparisonScreenState();
}

class _ComparisonData {
  const _ComparisonData({
    required this.routines,
    required this.linkedIndex,
    required this.comparison,
    required this.previousComparison,
    required this.savedResult,
    required this.assessmentCount,
  });
  final List<PersonalizedRoutine> routines;
  final int linkedIndex, assessmentCount;
  final ScreeningResponseComparison? comparison, previousComparison;
  final MLScreeningResult? savedResult;
}

class _ScreeningProgressComparisonScreenState
    extends State<ScreeningProgressComparisonScreen> {
  Future<_ComparisonData>? data;
  bool starting = false;
  String? error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    data ??= _load();
  }

  Future<_ComparisonData> _load() async {
    final app = AppScope.of(context);
    final session = widget.assessment;
    if (app.user?.uid != session.parentId ||
        app.selectedChild?.id != session.childId) {
      throw StateError('Select the child who owns this assessment.');
    }
    final historyDeadline = DateTime.now().add(const Duration(seconds: 5));
    while (app.loadingSessions && DateTime.now().isBefore(historyDeadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final owner = '${session.parentId}/${session.childId}';
    final routines = await app.personalizedRoutines.load(owner);
    final index = routines.indexWhere(
      (routine) => routine.assessmentSessionIds.contains(session.sessionId),
    );
    if (index < 0) throw StateError('The linked routine could not be found.');
    final originalId = routines.first.snapshot['baselineSessionId'] as String;
    final previousId = routines[index].snapshot['baselineSessionId'] as String;
    // App startup and Firestore history restoration can finish just after the
    // result screen becomes interactive. Bound the wait to the two records
    // required for this comparison instead of treating missing history as an
    // empty result permanently.
    while ((app.sessionById(originalId) == null ||
            app.sessionById(session.sessionId) == null) &&
        DateTime.now().isBefore(historyDeadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final original = app.sessionById(originalId);
    final previous = app.sessionById(previousId);
    final saved = await app.store
        .loadMLResult(session)
        .timeout(app.writeTimeout);
    final count = await app.countCycleAssessments(
      session.parentId,
      session.childId,
      app.sessions,
      routineStore: app.personalizedRoutines,
    );
    return _ComparisonData(
      routines: routines,
      linkedIndex: index,
      comparison: original == null
          ? null
          : ScreeningResponseComparison.create(original, session),
      previousComparison: index == 0 || previous == null
          ? null
          : ScreeningResponseComparison.create(previous, session),
      savedResult: saved,
      assessmentCount: count,
    );
  }

  Future<void> _startNext(_ComparisonData loaded) async {
    if (starting) return;
    final comparison = loaded.comparison;
    if (comparison == null ||
        comparison.remainingConcerns == 0 ||
        loaded.routines.length >= 4 ||
        loaded.linkedIndex != loaded.routines.length - 1 ||
        loaded.savedResult?.isDomainML != true) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Start next 15-day routine?'),
        content: const AppText(
          'This creates a separate supportive routine from the latest saved assessment. Earlier routines and assessments will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Start Routine'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      starting = true;
      error = null;
    });
    try {
      final app = AppScope.of(context);
      final owner =
          '${widget.assessment.parentId}/${widget.assessment.childId}';
      final routine = await app.personalizedRoutines.start(
        owner,
        widget.assessment,
        await ClientActivityCatalog.load(),
        DateTime.now(),
      );
      if (!mounted || app.selectedChild?.id != widget.assessment.childId) {
        return;
      }
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => PersonalizedRoutineScreen(
            owner: owner,
            routine: routine,
            store: app.personalizedRoutines,
          ),
        ),
      );
      if (mounted) setState(() => data = _load());
    } catch (failure) {
      if (mounted) {
        setState(
          () => error = failure is StateError
              ? failure.message.toString()
              : 'The next routine could not be created. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Screening progress comparison')),
    body: SafeArea(
      child: FutureBuilder<_ComparisonData>(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ScreenContent(
              children: [
                InfoCard(
                  title: 'Comparison unavailable',
                  message: snapshot.error.toString(),
                  child: TextButton(
                    onPressed: () => setState(() => data = _load()),
                    child: const AppText('Retry'),
                  ),
                ),
              ],
            );
          }
          final loaded = snapshot.data!;
          final comparison = loaded.comparison;
          if (comparison == null) {
            return ScreenContent(
              children: [
                const InfoCard(
                  title: 'Question comparison unavailable',
                  message: 'The complete historical 40-question answers needed for an accurate comparison are unavailable. No response changes have been inferred.',
                ),
                _RoutineHistory(routines: loaded.routines),
                const InfoCard(
                  title: 'Screening reminder',
                  message: AppStrings.disclaimer,
                ),
              ],
            );
          }
          final improved = comparison.count(ResponseChangeStatus.improved);
          final persistent = comparison.count(ResponseChangeStatus.persistent);
          final newConcerns = comparison.count(ResponseChangeStatus.newConcern);
          final remaining = comparison.remainingConcerns;
          final fourComplete =
              loaded.routines.length >= 4 &&
              loaded.routines.take(4).every((routine) => routine.complete);
          final canStart =
              remaining > 0 &&
              loaded.routines.length < 4 &&
              loaded.linkedIndex == loaded.routines.length - 1 &&
              loaded.savedResult?.isDomainML == true;
          return ScreenContent(
            children: [
              AppText(
                'Overall comparison summary',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              AppText('Completed assessments: ${loaded.assessmentCount}'),
              InfoCard(
                title: improved == 0
                    ? 'Previously identified concerns remain'
                    : 'Positive response changes recorded',
                message: improved == 0
                    ? 'Your latest assessment shows that the previously identified concerns are still present. You may continue with another supportive 15-day activity routine and discuss persistent concerns with a qualified healthcare professional.'
                    : 'Well done! Your latest assessment responses show positive changes in the areas listed below. Keep supporting your child at their own pace.',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: AppText('$improved positive changes')),
                  Chip(label: AppText('$persistent persistent concerns')),
                  Chip(label: AppText('$newConcerns newly reported concerns')),
                  Chip(label: AppText('$remaining current concerns')),
                ],
              ),
              if (loaded.previousComparison case final previous?) ...[
                const SizedBox(height: 16),
                InfoCard(
                  title: 'Since the immediately preceding assessment',
                  message:
                      '${previous.count(ResponseChangeStatus.improved)} positive response changes, ${previous.count(ResponseChangeStatus.persistent)} persistent concerns, and ${previous.count(ResponseChangeStatus.newConcern)} newly reported concerns.',
                ),
              ],
              const SizedBox(height: 16),
              AppText(
                'Original screening vs latest assessment scores',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final domain in comparison.domains)
                _DomainComparisonCard(domain: domain),
              const SizedBox(height: 16),
              _RoutineHistory(routines: loaded.routines),
              const SizedBox(height: 16),
              AppText(
                'Recommended next steps',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (remaining == 0)
                const InfoCard(
                  title: 'No screening concerns remain in these responses',
                  message: 'No additional activities are suggested from this questionnaire. Continue ordinary developmental support and consult a qualified professional whenever you have concerns.',
                )
              else if (fourComplete)
                InfoCard(
                  title: 'Professional review recommended',
                  message: 'The screening responses continue to indicate persistent concerns. We recommend consulting a qualified child psychiatrist or developmental healthcare professional for further evaluation.',
                  child: TextButton(
                    onPressed: () => routineReferral(context),
                    child: const AppText('View Referral Options'),
                  ),
                )
              else if (canStart)
                PrimaryButton(
                  label: 'Start Next 15-Day Routine',
                  loading: starting,
                  onPressed: () => _startNext(loaded),
                ),
              if (remaining > 0 && !fourComplete)
                TextButton(
                  onPressed: () => routineReferral(context),
                  child: const AppText('View Referral Options'),
                ),
              if (error != null) AppText(error!),
              const InfoCard(
                title: 'Non-diagnostic comparison',
                message: 'Response changes do not establish clinical improvement or treatment effectiveness. AutiSense is a screening and support tool, not a medical diagnosis.',
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _DomainComparisonCard extends StatelessWidget {
  const _DomainComparisonCard({required this.domain});
  final DomainResponseComparison domain;

  Color _color(BuildContext context, ResponseChangeStatus status) =>
      switch (status) {
        ResponseChangeStatus.improved => Colors.green.shade700,
        ResponseChangeStatus.persistent => Colors.amber.shade800,
        ResponseChangeStatus.newConcern => Theme.of(context).colorScheme.error,
        ResponseChangeStatus.unchanged => Theme.of(context).colorScheme.outline,
      };

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            '${domain.domain.name[0].toUpperCase()}${domain.domain.name.substring(1)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          AppText(
            'Original score ${domain.originalScore}/10  â†’  Latest score ${domain.currentScore}/10',
          ),
          AppText(
            '${domain.count(ResponseChangeStatus.improved)} positive changes â€¢ ${domain.count(ResponseChangeStatus.persistent)} persistent â€¢ ${domain.count(ResponseChangeStatus.newConcern)} new',
          ),
          const Divider(height: 24),
          for (final item in domain.questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    'Q${item.question.number}: ${item.question.text}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  AppText(
                    'Previous: ${item.previous ? 'Yes' : 'No'} â€¢ Current: ${item.current ? 'Yes' : 'No'}',
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: _color(context, item.status),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: AppText(
                          item.status.label,
                          style: TextStyle(
                            color: _color(context, item.status),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _RoutineHistory extends StatelessWidget {
  const _RoutineHistory({required this.routines});
  final List<PersonalizedRoutine> routines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppText('Routine history', style: Theme.of(context).textTheme.titleLarge),
      if (routines.isEmpty) const AppText('No 15-day routines saved.'),
      for (var index = 0; index < routines.length; index++)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: AppText('Routine ${index + 1}'),
          subtitle: AppText(
            '${routines[index].snapshot['createdAt'].toString().split('T').first} â€¢ ${routines[index].complete ? '15 days finalized' : 'Day ${routines[index].currentDay} of 15'}',
          ),
          trailing: Icon(
            routines[index].complete ? Icons.check_circle : Icons.schedule,
          ),
        ),
    ],
  );
}
