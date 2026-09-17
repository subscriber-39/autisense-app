import 'dart:async';

import 'package:autism_care_app/models/screening_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/services/project_screening_rubric.dart';
import 'package:autism_care_app/screens/screening/screening_navigation.dart';
import 'package:autism_care_app/screens/referral/referral_screen.dart';
import 'package:autism_care_app/state/app_state.dart';

import 'client_reconciliation_test.dart' show rubricFixture;
import 'fakes.dart';

void main() {
  const boundaries = {
    0: ProjectBand.low,
    2: ProjectBand.low,
    3: ProjectBand.mild,
    5: ProjectBand.mild,
    6: ProjectBand.moderate,
    7: ProjectBand.moderate,
    8: ProjectBand.severe,
    10: ProjectBand.severe,
  };
  const reverse = {
    'social': [9],
    'speech': [4, 7, 10],
    'cognitive': [4, 5, 10],
    'motor': [1, 3, 5, 7, 9],
  };
  for (final domain in ScreeningDomain.values) {
    for (final boundary in boundaries.entries) {
      test('${domain.name} ${boundary.key}/10 is ${boundary.value.name}', () {
        final scores = List.filled(4, 0)..[domain.index] = boundary.key;
        final result = ProjectScreeningRubric.score(rubricFixture(scores));
        expect(result.scores[domain], boundary.key);
        expect(
          ProjectScreeningRubric.band(result.scores[domain]!),
          boundary.value,
        );
        for (final other in ScreeningDomain.values.where((d) => d != domain)) {
          expect(result.scores[other], 0);
        }
      });
    }
    for (final index in reverse[domain.name]!) {
      test('${domain.name}_$index reverse Yes=1 and No=0 independently', () {
        final zero = rubricFixture([0, 0, 0, 0]);
        final number = domain.index * 10 + index;
        expect(ScreeningQuestions.all[number - 1].riskResponse, isTrue);
        final changed = zero.copyWith(
          answers: [
            for (final a in zero.answers)
              if (a.questionNumber == number)
                ScreeningAnswer.fromMap({...a.toMap(), 'response': true})
              else
                a,
          ],
        );
        expect(ProjectScreeningRubric.score(changed).scores[domain], 1);
        expect(ProjectScreeningRubric.score(zero).total, 0);
      });
    }
    for (final viaAvailability in [false, true]) {
      testWidgets(
        '${domain.name} Severe routes to Referral; reopened=$viaAvailability',
        (tester) async {
          final store = FakeFirestoreService();
          final state = await signedInState(store: store);
          await state.addChild(testChild());
          final session = rubricFixture(List.filled(4, 0)..[domain.index] = 8);
          await store.saveSession(session);
          await flush();
          var destination = 0;
          await tester.pumpWidget(
            AppScope(
              state: state,
              child: MaterialApp(
                theme: AppTheme.light,
                home: StatefulBuilder(
                  builder: (context, setState) => Scaffold(
                    body: destination == 3
                        ? const ReferralScreen()
                        : TextButton(
                            onPressed: () => openScreening(
                              context,
                              sessionId: session.sessionId,
                              onNavigate: (value) =>
                                  setState(() => destination = value),
                            ),
                            child: const Text('Open fixture'),
                          ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open fixture'));
          await tester.pumpAndSettle();
          if (viaAvailability) {
            await tester.pageBack();
            await tester.pumpAndSettle();
            await tester.tap(find.text('Open fixture'));
            await tester.pumpAndSettle();
          }
          expect(find.text('Questionnaire AI availability'), findsNothing);
          final action = find.text('Find professional support');
          await tester.ensureVisible(action);
          await tester.tap(action);
          await tester.pumpAndSettle();
          expect(destination, 3);
          expect(find.byType(ReferralScreen), findsOneWidget);
          expect(find.text('Nearby referral options'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          state.dispose();
        },
      );
    }
  }
  test('39 cannot submit; 40 persists once; duplicate completion leaves history unchanged', () async {
    final store = FakeFirestoreService();
    final state = await signedInState(store: store);
    await state.addChild(testChild());
    await flush();
    final session = await state.startScreening();
    for (var i = 0; i < 39; i++) {
      await state.answer(session.sessionId, false);
    }
    final incomplete = state.activeSession!;
    expect(incomplete.answers.length, 39);
    expect(incomplete.isComplete, isFalse);
    expect(() => ProjectScreeningRubric.score(incomplete), throwsStateError);
    await state.answer(session.sessionId, false);
    final saved = store.sessions[session.sessionId]!.toMap();
    expect(store.sessions.length, 1);
    expect(store.sessions[session.sessionId]!.answers.length, 40);
    expect(store.sessions[session.sessionId]!.isComplete, isTrue);
    await expectLater(state.answer(session.sessionId, true), throwsStateError);
    await state.retrySave(session.sessionId);
    expect(store.sessions[session.sessionId]!.toMap(), saved);
    expect(store.sessions.length, 1);
    state.dispose();
  });
  test(
    'Switching child during autosave cannot import answers into another child',
    () async {
      final store = FakeFirestoreService();
      final state = await signedInState(store: store);
      await state.addChild(testChild(id: 'a'));
      await state.addChild(testChild(id: 'b'));
      await flush();
      state.selectChild('a');
      await flush();
      final a = await state.startScreening();
      final gate = Completer<void>();
      store.saveGate = gate;
      final pending = state.answer(a.sessionId, true);
      await flush();
      state.selectChild('b');
      await flush();
      expect(state.sessions, isEmpty);
      gate.complete();
      await pending;
      store.saveGate = null;
      await flush();
      expect(state.activeSession, isNull);
      final b = await state.startScreening();
      await state.answer(b.sessionId, false);
      expect(store.sessions[a.sessionId]!.childId, 'a');
      expect(store.sessions[a.sessionId]!.answers.single.response, isTrue);
      expect(store.sessions[b.sessionId]!.childId, 'b');
      expect(store.sessions[b.sessionId]!.answers.single.response, isFalse);
      state.selectChild('a');
      await flush();
      expect(state.activeSession!.sessionId, a.sessionId);
      state.dispose();
    },
  );
}
