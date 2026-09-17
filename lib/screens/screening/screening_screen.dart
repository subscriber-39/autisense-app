import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../widgets/data_status.dart';
import '../../widgets/info_card.dart';
import 'screening_landing_summary.dart';
import 'screening_history.dart';
import 'screening_navigation.dart';

class ScreeningScreen extends StatelessWidget {
  const ScreeningScreen({super.key, this.onNavigate});
  final ValueChanged<int>? onNavigate;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return ScreenContent(
      children: [
        AppText(
          'AutiSense screening',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        const AppText(
          '40 Yes/No questions: 10 each for Social, Speech, Cognitive, and Motor. Answer based on your child’s usual behavior.',
        ),
        const SizedBox(height: 16),
        const _ScreeningNotice(),
        const DataStatus(),
        if (state.selectedChild == null)
          const InfoCard(
            title: 'Choose a child first',
            message: 'Register or select your child on the Home tab.',
          )
        else ...[
          AppText('Selected child: ${state.selectedChild!.fullName}'),
          const SizedBox(height: 16),
          ScreeningLandingSummary(
            onNavigate: onNavigate,
            onStart: () => openScreening(context, onNavigate: onNavigate),
          ),
          ScreeningHistory(onNavigate: onNavigate, compact: true),
        ],
      ],
    );
  }
}

class _ScreeningNotice extends StatelessWidget {
  const _ScreeningNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const ValueKey('screening-about-notice'),
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  'AutiSense provides a non-diagnostic screening result based on your questionnaire responses.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
