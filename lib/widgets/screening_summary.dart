import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/screening_dates.dart';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'info_card.dart';
import 'primary_button.dart';

class ScreeningSummary extends StatelessWidget {
  const ScreeningSummary({super.key, required this.onStart});
  final VoidCallback onStart;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final child = state.selectedChild;
    final parentId = state.user?.uid;
    final active = state.activeSession;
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
    final last = active ?? completed.firstOrNull ?? state.sessions.firstOrNull;
    return InfoCard(
      title: active != null ? 'Screening in progress' : 'Your latest screening',
      message: last == null
          ? 'No screening recorded for this child.'
          : '${last.isComplete ? 'Completed' : 'Incomplete'} • ${ScreeningDates.display(last, locale: Localizations.localeOf(context).toLanguageTag())}\n${last.isComplete ? (last.classifierVersion == 'unscored-v1' ? 'View saved screening in history' : 'View saved screening') : '${last.answers.length} of 40 questions answered'}',
      icon: LucideIcons.clipboardCheck,
      child: PrimaryButton(
        label: active != null ? 'Resume Screening' : 'Start Screening',
        loading: state.saving,
        onPressed: state.saving ? null : onStart,
      ),
    );
  }
}
