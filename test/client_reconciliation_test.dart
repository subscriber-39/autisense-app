import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:autism_care_app/models/child_profile.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/project_screening_rubric.dart';
import 'package:autism_care_app/services/screening_service.dart';
import 'package:autism_care_app/ai/services/future_fusion_policy.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/widgets/navigation/app_bottom_nav.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import 'fakes.dart';

ScreeningSession rubricFixture(List<int> scores) => ScreeningSession(
  sessionId: 'fixture',
  childId: 'child-a',
  parentId: 'parent-a',
  startedAt: DateTime(2026),
  completedAt: DateTime(2026),
  isComplete: true,
  currentQuestionIndex: 39,
  answers: ScreeningQuestions.all
      .map(
        (q) => ScreeningAnswer(
          questionNumber: q.number,
          domain: q.domain,
          questionText: q.text,
          response: (q.number - 1) % 10 < scores[q.domain.index]
              ? q.riskResponse
              : !q.riskResponse,
          answeredAt: DateTime(2026),
        ),
      )
      .toList(),
);

void main() {
  test(
    'Existing child aged seven cannot start a new baseline screening',
    () async {
      final store = FakeFirestoreService();
      final state = await signedInState(store: store);
      final now = DateTime.now();
      final child = ChildProfile.fromMap({
        ...testChild().toMap(),
        'dateOfBirth': Timestamp.fromDate(
          DateTime(now.year - 7, now.month, now.day),
        ),
      });
      await store.saveChild(child);
      await flush();
      await expectLater(state.startScreening(), throwsArgumentError);
      expect(store.sessions, isEmpty);
      state.dispose();
    },
  );
  final source = jsonDecode(
    File('test/fixtures/autisense_questionnaire_v1.json').readAsStringSync(),
  ) as Map;
  test('Exact client wording, order, intros, stable IDs and 40/10 counts', () {
    expect(ScreeningQuestions.version, 'autisense_screening_10x4_v1');
    expect(ScreeningQuestions.all.length, 40);
    expect(ScreeningQuestions.all.map((q) => q.id).toSet().length, 40);
    for (final d in ScreeningDomain.values) {
      final items = ScreeningQuestions.all.where((q) => q.domain == d).toList();
      expect(items.map((q) => q.text).toList(), source['content'][d.name]);
      expect(ScreeningQuestions.intros[d], source['intros'][d.name]);
      for (var i = 0; i < 10; i++) {
        expect(items[i].id, '${d.name}_${(i + 1).toString().padLeft(2, '0')}');
        expect(items[i].number, d.index * 10 + i + 1);
      }
    }
  });
  for (final d in ScreeningDomain.values) {
    test('${d.name}: every supplied reverse direction', () {
      final expected = [
        [9],
        [4, 7, 10],
        [4, 5, 10],
        [1, 3, 5, 7, 9],
      ][d.index];
      for (final q in ScreeningQuestions.all.where((q) => q.domain == d)) {
        expect(q.riskResponse, expected.contains((q.number - 1) % 10 + 1));
      }
    });
    test('${d.name} severe cannot be averaged down by three Low domains', () {
      final scores = List.filled(4, 0)..[d.index] = 8;
      final result = ProjectScreeningRubric.score(rubricFixture(scores));
      expect(result.referral, isTrue);
      expect(result.total, 8);
    });
  }
  for (var i = 0; i <= 10; i++) {
    test('Project rubric boundary $i and totals', () {
      final result = ProjectScreeningRubric.score(
        rubricFixture(List.filled(4, i)),
      );
      expect(result.scores.values, everyElement(i));
      expect(result.total, i * 4);
      expect(
        ProjectScreeningRubric.band(i),
        i <= 2
            ? ProjectBand.low
            : i <= 5
            ? ProjectBand.mild
            : i <= 7
            ? ProjectBand.moderate
            : ProjectBand.severe,
      );
      expect(result.referral, i >= 8);
    });
  }
  test('No incomplete, duplicate or wrong-version rubric', () {
    final good = rubricFixture([0, 0, 0, 0]);
    expect(
      () => ProjectScreeningRubric.score(
        good.copyWith(answers: good.answers.take(39).toList()),
      ),
      throwsStateError,
    );
    expect(
      () => ProjectScreeningRubric.score(
        good.copyWith(answers: List.filled(40, good.answers.first)),
      ),
      throwsStateError,
    );
    final old = ScreeningSession.fromMap({
      ...good.toMap(),
      'questionnaireVersion': 'development-v1',
    });
    expect(() => ProjectScreeningRubric.score(old), throwsStateError);
    expect(
      () => ScreeningService().answer(old.copyWith(isComplete: false), true),
      throwsStateError,
    );
    expect(ScreeningSession.fromMap(old.toMap()).toMap(), old.toMap());
    expect(() => ScreeningService().answer(good, true), throwsStateError);
  });
  test(
    'Old draft is retained but a distinct current session starts and resumes',
    () async {
      final store = FakeFirestoreService();
      final state = await signedInState(store: store);
      await state.addChild(testChild());
      await flush();
      final old = ScreeningSession(
        sessionId: 'legacy-draft',
        childId: state.selectedChild!.id,
        parentId: state.user!.uid,
        startedAt: DateTime(2025),
        questionnaireVersion: 'development-v1',
      );
      await store.saveSession(old);
      await flush();
      expect(state.activeSession, isNull);
      final fresh = await state.startScreening();
      expect(fresh.sessionId, isNot(old.sessionId));
      expect(fresh.questionnaireVersion, ScreeningQuestions.version);
      expect(store.sessions[old.sessionId]!.toMap(), old.toMap());
      expect((await state.startScreening()).sessionId, fresh.sessionId);
      state.dispose();
    },
  );
  test('Future fusion stays 50/50 and unavailable', () {
    expect(FutureFusionPolicy.questionnaireWeight, .5);
    expect(FutureFusionPolicy.dlWeight, .5);
    expect(FutureFusionPolicy.combinedAvailable, isFalse);
  });
  test(
    'PDF never rescores current or legacy answers without a saved result',
    () {
      final current = rubricFixture([8, 0, 0, 0]);
      final old = ScreeningSession.fromMap({
        ...current.toMap(),
        'questionnaireVersion': 'development-v1',
        'totalScore': 4,
        'provisionalSeverity': 'No ASD Indicators',
      });
      final report = CareReport(
        childName: 'Fixture',
        screenings: [current, old],
        support: const SupportSnapshot(),
        createdAt: DateTime(2026),
      );
      final lines = report.lines.join('\n');
      expect(lines, contains('AutiSense'));
      expect(lines, isNot(contains('/10')));
      expect(lines, isNot(contains('/40')));
      expect(lines, isNot(contains('Severe')));
      expect(lines, isNot(contains('development-v1')));
      expect(lines, contains('40 answers recorded.'));
      expect(lines, contains('A result summary is not available'));
      expect(old.totalScore, 4);
    },
  );
  for (final urdu in [false, true]) {
    testWidgets(
      'Selected pill contains icon and label for all tabs, large text RTL=$urdu',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (var index = 0; index < 5; index++) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              locale: Locale(urdu ? 'ur' : 'en'),
              supportedLocales: const [Locale('en'), Locale('ur')],
              localizationsDelegates: const [
                CareLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
                child: Scaffold(
                  bottomNavigationBar: AppBottomNav(
                    index: index,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final pill = find.byKey(ValueKey('nav-pill-$index'));
          final rect = tester.getRect(pill);
          final icon = tester.getRect(
            find.descendant(of: pill, matching: find.byType(Icon)),
          );
          final label = tester.getRect(
            find.descendant(of: pill, matching: find.byType(Text)),
          );
          expect(
            rect.contains(icon.topLeft) && rect.contains(icon.bottomRight),
            isTrue,
          );
          expect(
            rect.contains(label.topLeft) && rect.contains(label.bottomRight),
            isTrue,
          );
          expect(find.byType(CareNavItem), findsNWidgets(5));
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
