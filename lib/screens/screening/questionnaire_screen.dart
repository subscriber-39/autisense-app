import '../../widgets/cards/glass_card.dart';
import '../../widgets/feedback/loading_state.dart';

import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../data/screening_questions.dart';
import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import 'screening_result_screen.dart';

class QuestionnaireScreen extends StatelessWidget {
  const QuestionnaireScreen({
    super.key,
    required this.sessionId,
    required this.childName,
  });
  final String sessionId, childName;
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      /* AppState exposes the retained draft and retry error. */
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final session = state.sessionById(sessionId);
    if (session == null) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Screening')),
        body: const Center(
          child: AppText('This screening is no longer available.'),
        ),
      );
    }
    if (session.isComplete && !state.hasUnconfirmedSave) {
      return ScreeningResultScreen(session: session, childName: childName);
    }
    if (session.questionnaireVersion != ScreeningQuestions.version ||
        session.currentQuestionIndex < 0 ||
        session.currentQuestionIndex >= 40) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Screening')),
        body: const ScreenContent(
          children: [
            InfoCard(
              title: 'Questionnaire version unavailable',
              message: 'This session was created with a different questionnaire version. Please contact support.',
            ),
          ],
        ),
      );
    }
    final question = ScreeningQuestions.all[session.currentQuestionIndex];
    final answer = session.answers
        .where((a) => a.questionNumber == question.number)
        .firstOrNull;
    final blocked = state.saving || state.hasUnconfirmedSave;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: MediaQuery.textScalerOf(context).scale(16) > 24
            ? 96
            : kToolbarHeight,
        title: AppText(childName),
        actions: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width * .45,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const AppText('Save & exit', textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ScreenContent(
          children: [
            const AppText(ScreeningQuestions.notice),
            const SizedBox(height: 16),
            AppText(
              question.domain.name.toUpperCase(),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            AppText('Question ${question.number} of 40'),
            AppText(
              'Domain ${question.domain.index + 1} of 4 · ${(question.number - 1) % 10 + 1} of 10',
            ),
            if ((question.number - 1) % 10 == 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  ScreeningQuestions.intros[question.domain]!,
                  textDirection: TextDirection.ltr,
                ),
              ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: session.answers.length / 40,
              semanticsLabel: context.tr(
                '${session.answers.length} of 40 answered',
              ),
            ),
            const SizedBox(height: 28),
            GlassCard(
              accent: true,
              child: Text(
                question.text,
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            const SizedBox(height: 24),
            if (answer != null)
              AppText('Saved answer: ${answer.response ? 'Yes' : 'No'}'),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Yes',
              onPressed: blocked
                  ? null
                  : () => _run(() => state.answer(sessionId, true)),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'No',
              onPressed: blocked
                  ? null
                  : () => _run(() => state.answer(sessionId, false)),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: blocked || session.currentQuestionIndex == 0
                  ? null
                  : () => _run(() => state.back(sessionId)),
              child: const AppText('Back'),
            ),
            if (state.saving)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    LoadingState(label: 'Saving your progress...'),
                    SizedBox(height: 8),
                    AppText('Saving your progress...'),
                  ],
                ),
              ),
            if (state.saveError != null)
              InfoCard(
                title: 'Save not confirmed',
                message: state.saveError!,
                child: PrimaryButton(
                  label: 'Retry save',
                  onPressed: state.saving
                      ? null
                      : () => _run(() => state.retrySave(sessionId)),
                ),
              ),
            const SizedBox(height: 12),
            AppText(
              state.hasUnconfirmedSave
                  ? 'Your latest changes have not been confirmed by the server. Reconnect and retry before continuing.'
                  : 'Answers are saved after each selection. You can exit and resume this session later.',
            ),
          ],
        ),
      ),
    );
  }
}
