import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../services/screening_dates.dart';

import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import 'screening_result_screen.dart';
import 'screening_navigation.dart';

class ScreeningHistory extends StatelessWidget {
  const ScreeningHistory({super.key, this.onNavigate, this.compact = false});
  final bool compact;
  final ValueChanged<int>? onNavigate;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          'Screening history',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        if (state.sessions.isEmpty)
          const InfoCard(
            title: 'No screenings yet',
            message:
                'Saved screenings for the selected child will appear here.',
          ),
        for (final session in state.sessions)
          Card(
            child: ListTile(
              isThreeLine: !compact,
              title: AppText(
                ScreeningDates.display(
                  session,
                  locale: Localizations.localeOf(context).toLanguageTag(),
                  unavailable: context.tr('Not recorded'),
                ),
              ),
              subtitle: AppText(
                compact
                    ? '${session.isComplete ? 'Completed' : 'Incomplete'} • ${session.answers.length} answers'
                    : '${session.isComplete ? 'Completed' : 'Incomplete'} • ${session.answers.length}/40 answers\n${session.isComplete ? (session.classifierVersion == 'unscored-v1' ? 'View saved screening' : 'View saved screening') : 'Not scored'}',
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () async {
                if (!session.isComplete) {
                  await openScreening(
                    context,
                    onNavigate: onNavigate,
                    sessionId: session.sessionId,
                  );
                  return;
                }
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
                if (context.mounted && destination != null) {
                  onNavigate?.call(destination);
                }
              },
            ),
          ),
      ],
    );
  }
}
