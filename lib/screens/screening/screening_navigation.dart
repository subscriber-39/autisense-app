import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import 'questionnaire_screen.dart';
import '../../data/screening_questions.dart';
import '../../models/child_profile.dart';
import '../../core/constants/app_strings.dart';
import '../../services/firestore_service.dart';

Future<void> openScreening(
  BuildContext context, {
  ValueChanged<int>? onNavigate,
  String? sessionId,
}) async {
  final state = AppScope.of(context);
  if (state.selectedChild == null) {
    showComingSoon(context, 'Register and select a child on Home first.');
    return;
  }
  if (state.saving) return;
  final child = state.selectedChild!;
  var session = sessionId == null
      ? state.activeSession
      : state.sessionById(sessionId);
  if (session != null &&
      session.questionnaireVersion != ScreeningQuestions.version) {
    session = state.activeSession;
    showComingSoon(
      context,
      'This earlier questionnaire draft is retained in history. A separate current-version screening will start; old answers will not be copied.',
    );
  } else if (session == null &&
      state.sessions.any(
        (s) =>
            !s.isComplete &&
            s.questionnaireVersion != ScreeningQuestions.version,
      )) {
    showComingSoon(
      context,
      'Earlier questionnaire drafts are retained in history. New screenings use the updated 40-question version without copying old answers.',
    );
  }
  if (session == null) {
    if (!ChildProfile.isEligible(child.dateOfBirth, DateTime.now())) {
      showComingSoon(context, AppStrings.ageError);
      return;
    }
    try {
      session = await state.startScreening();
    } catch (_) {
      session = state.activeSession;
    }
  }
  if (!context.mounted) return;
  if (session == null) {
    showComingSoon(
      context,
      'Screening is not ready. Check your connection and retry loading.',
    );
    return;
  }
  final assessment = session;
  if (assessment.sessionId.startsWith('postcycle~')) {
    final eligible = await state.canOpenAssessment(assessment);
    if (!context.mounted || state.selectedChild?.id != child.id) return;
    if (!eligible) {
      showComingSoon(context, AssessmentEligibilityException.message);
      return;
    }
  }
  final destination = await Navigator.push<int>(
    context,
    MaterialPageRoute(
      builder: (_) => QuestionnaireScreen(
        sessionId: assessment.sessionId,
        childName: child.fullName,
      ),
    ),
  );
  if (context.mounted && destination != null) onNavigate?.call(destination);
}
