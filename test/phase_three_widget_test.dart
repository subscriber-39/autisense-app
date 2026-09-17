import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/ai/models/ai_errors.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';
import 'package:autism_care_app/screens/screening/ml_result_screen.dart';
import 'package:autism_care_app/screens/screening/questionnaire_screen.dart';
import 'package:autism_care_app/screens/facial_scan/facial_scan_screen.dart';
import 'package:autism_care_app/screens/combined_result/combined_result_screen.dart';
import 'package:autism_care_app/state/app_state.dart';

import 'fakes.dart';
import 'phase_three_ai_test.dart'
    show StubClassifier, completeSession, resultFixture;

void main() {
  testWidgets(
    'Production-default questionnaire completes 40 answers and reaches a safe unavailable result',
    (tester) async {
      final store = FakeFirestoreService();
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
      );
      state.start();
      await flush();
      await state.addChild(testChild());
      await flush();
      final session = await state.startScreening();
      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            home: QuestionnaireScreen(
              sessionId: session.sessionId,
              childName: 'Ali',
            ),
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.ensureVisible(find.text('No'));
        await tester.tap(find.text('No'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Screening results'), findsWidgets);
      expect(store.sessions[session.sessionId]!.answers.length, 40);
      expect(store.sessions[session.sessionId]!.isComplete, true);
      expect(store.sessions[session.sessionId]!.totalScore, isNull);
      expect(store.mlResults, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  testWidgets(
    'Questionnaire unavailable screen shows retry, disclaimer and return path',
    (tester) async {
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: FakeFirestoreService(),
        aiInference: AIInferenceService(
          classifier: StubClassifier(failure: const ModelNotFoundException()),
        ),
      );
      state.start();
      await flush();
      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            home: MLResultScreen(session: completeSession(), childName: 'Ali'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('A result summary is not available for this screening. Your answers remain saved in history.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text(AppStrings.disclaimer), findsOneWidget);
      expect(find.text('Return Home'), findsOneWidget);
      expect(find.textContaining('Model confidence:'), findsNothing);
      expect(find.textContaining('Version:'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  testWidgets('Saved result keeps technical metadata and confidence out of parent UI', (
    tester,
  ) async {
    final state = AppState(
      authService: FakeAuthService(current: parent),
      store: FakeFirestoreService(),
      aiInference: AIInferenceService(classifier: StubClassifier()),
    );
    state.start();
    await flush();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          home: MLResultScreen(session: completeSession(), childName: 'Ali'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Model confidence: 70.0%'), findsNothing);
    expect(find.text('Version: test-v1'), findsNothing);
    expect(
      find.text('This is a screening result, not a diagnosis.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
  testWidgets(
    'Facial skip reaches questionnaire-only summary without a fabricated score',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: FacialScanScreen(childName: 'Ali')),
      );
      expect(find.text('Facial screening unavailable'), findsOneWidget);
      await tester.tap(find.text('Skip Facial Scan'));
      await tester.pumpAndSettle();
      expect(find.text('About your screening'), findsOneWidget);
      expect(find.text('Questionnaire result unavailable'), findsOneWidget);
      expect(find.text(AppStrings.disclaimer), findsOneWidget);
    },
  );
  testWidgets(
    'Summary with questionnaire result identifies severity source and supports narrow screens',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: CombinedResultScreen(childName: 'Ali', result: resultFixture()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('About your screening'), findsOneWidget);
      expect(find.text('Model confidence: 70.0%'), findsNothing);
    },
  );
}
