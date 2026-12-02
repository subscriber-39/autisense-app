import 'package:flutter/material.dart';

import '../../services/screening_dates.dart';

import '../../core/l10n/app_localizations.dart';
import '../../models/screening_session.dart';
import '../../data/screening_questions.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import 'ml_result_screen.dart';
import 'project_rubric_screen.dart';
import '../../ai/models/questionnaire_result_contract.dart';

class ScreeningResultScreen extends StatelessWidget {
  const ScreeningResultScreen({
    super.key,
    required this.session,
    required this.childName,
  });
  final ScreeningSession session;
  final String childName;
  @override
  Widget build(BuildContext context) => QuestionnaireResults.accepts(session)
      ? MLResultScreen(session: session, childName: childName)
      : session.questionnaireVersion == ScreeningQuestions.version
      ? ProjectRubricScreen(session: session, childName: childName)
      : session.classifierVersion == 'unscored-v1'
      ? MLResultScreen(session: session, childName: childName)
      : Scaffold(
          appBar: AppBar(title: const AppText('Saved screening')),
          body: SafeArea(
            child: ScreenContent(
              children: [
                Text(
                  childName,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                AppText(
                  ScreeningDates.display(
                    session,
                    locale: Localizations.localeOf(context).toLanguageTag(),
                  ),
                ),
                const InfoCard(
                  title: 'Earlier screening',
                  message: 'This screening used an earlier questionnaire. Your saved answers remain in history.',
                ),
                const AppText(ProjectRubricScreen.disclaimer),
                PrimaryButton(
                  label: 'Continue',
                  onPressed: () => Navigator.pop(context, 2),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 0),
                  child: const AppText('Return Home'),
                ),
              ],
            ),
          ),
        );
}
