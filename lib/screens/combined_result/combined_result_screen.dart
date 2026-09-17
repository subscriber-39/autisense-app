
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../ai/models/ml_screening_result.dart';
import '../../core/constants/app_strings.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../screening/ml_result_screen.dart';

class CombinedResultScreen extends StatelessWidget {
  const CombinedResultScreen({super.key, required this.childName, this.result});
  final String childName;
  final MLScreeningResult? result;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Screening Summary')),
    body: SafeArea(
      child: ScreenContent(
        children: [
          AppText(childName, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          const InfoCard(
            title: 'About your screening',
            message: 'Screening can support awareness and next-step guidance. Discuss any concerns with a qualified professional.',
          ),
          if (result != null) MLResultDetails(result: result!),
          if (result == null)
            const InfoCard(
              title: 'Questionnaire result unavailable',
              message: 'Your saved answers remain in screening history. A result summary is not available for this screening.',
            ),
          const SizedBox(height: 16),
          const InfoCard(
            title: 'Clinical disclaimer',
            message: AppStrings.disclaimer,
          ),
          const AppText('This is a screening result, not a diagnosis.'),
          PrimaryButton(
            label: 'Continue',
            onPressed: () => Navigator.pop(context, 0),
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
