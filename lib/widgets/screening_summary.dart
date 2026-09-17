import 'package:lucide_icons_flutter/lucide_icons.dart';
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
    final last = state.sessions.firstOrNull;
    final active = state.activeSession;
    return InfoCard(
      title: active != null ? 'Screening in progress' : 'Your latest screening',
      message: last == null
          ? 'No screening recorded for this child.'
          : '${last.isComplete ? 'Completed' : 'Incomplete'} • ${MaterialLocalizations.of(context).formatMediumDate(last.completedAt ?? last.startedAt)}\n${last.isComplete ? (last.classifierVersion == 'unscored-v1' ? 'View saved screening in history' : 'View saved screening') : '${last.answers.length} of 40 questions answered'}',
      icon: LucideIcons.clipboardCheck,
      child: PrimaryButton(
        label: active != null ? 'Resume Screening' : 'Start Screening',
        loading: state.saving,
        onPressed:
            state.loadingSessions ||
                state.sessionError != null ||
                state.dataError != null
            ? null
            : onStart,
      ),
    );
  }
}
