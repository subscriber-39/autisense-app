import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../ai/models/ml_screening_result.dart';
import '../../core/constants/app_strings.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../combined_result/combined_result_screen.dart';

/// No facial-health inference or photo collection is performed by this app.
class FacialScanScreen extends StatelessWidget {
  const FacialScanScreen({super.key, required this.childName, this.result});
  final String childName;
  final MLScreeningResult? result;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Facial Screening')),
    body: SafeArea(
      child: ScreenContent(
        children: [
          AppText(childName, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          const InfoCard(
            title: 'Facial screening unavailable',
            message: 'This app does not infer autism from facial appearance. No photo is collected, stored, or uploaded.',
          ),
          const InfoCard(
            title: 'Clinical disclaimer',
            message: AppStrings.disclaimer,
          ),
          PrimaryButton(
            label: 'Skip Facial Scan',
            onPressed: () async {
              final destination = await Navigator.push<int>(
                context,
                MaterialPageRoute(
                  builder: (_) => CombinedResultScreen(
                    childName: childName,
                    result: result,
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
}
