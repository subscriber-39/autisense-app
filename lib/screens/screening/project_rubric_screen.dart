import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../models/screening_session.dart';
import '../../services/project_screening_rubric.dart';
import '../../services/screening_dates.dart';
import '../../widgets/cards/glass_card.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';

class ProjectRubricScreen extends StatelessWidget {
  const ProjectRubricScreen({
    super.key,
    required this.session,
    required this.childName,
  });
  final ScreeningSession session;
  final String childName;
  static const disclaimer =
      'These screening results are intended to support awareness and next-step guidance and do not provide a medical diagnosis.';
  @override
  Widget build(BuildContext context) {
    ProjectRubricResult result;
    try {
      result = ProjectScreeningRubric.score(session);
    } catch (_) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Screening results')),
        body: const ScreenContent(
          children: [
            InfoCard(
              title: 'Result unavailable',
              message: 'We cannot display a result for these saved answers. Your screening history is unchanged.',
            ),
          ],
        ),
      );
    }
    String title(String value) =>
        '${value[0].toUpperCase()}${value.substring(1)}';
    return Scaffold(
      appBar: AppBar(title: const AppText('Screening results')),
      body: SafeArea(
        child: ScreenContent(
          children: [
            Text(childName, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            AppText(
              ScreeningDates.display(
                session,
                locale: Localizations.localeOf(context).toLanguageTag(),
              ),
            ),
            const AppText(disclaimer),
            const SizedBox(height: 20),
            for (final entry in result.scores.entries)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppText(
                      title(entry.key.name),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    AppText(
                      title(ProjectScreeningRubric.band(entry.value).name),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    AppText(
                      '${entry.value}/10',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            AppText(
              'Total: ${result.total}/40',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (result.referral)
              const InfoCard(
                title: 'Referral recommended',
                message: 'One or more areas show Severe indicators. A qualified professional can help you understand these results and discuss next steps.',
              ),
            PrimaryButton(
              label: result.referral ? 'Find professional support' : 'Continue',
              onPressed: () => Navigator.pop(context, result.referral ? 3 : 2),
            ),
          ],
        ),
      ),
    );
  }
}
