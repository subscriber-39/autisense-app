import 'package:autism_care_app/widgets/navigation/app_bottom_nav.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:autism_care_app/main.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/screens/screening/questionnaire_screen.dart';
import 'package:autism_care_app/widgets/app_text_field.dart';

import 'fakes.dart';
import 'build8_ensemble_integration_test.dart' show CountingFixture;

import 'package:autism_care_app/models/screening_question.dart';

import 'package:autism_care_app/ai/services/ai_inference_service.dart';

Future<void> tap(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder field(String label) =>
    find.byWidgetPredicate((w) => w is AppTextField && w.label == label);
void main() {
  testWidgets('Unavailable Firebase bootstrap shows a retryable setup screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      AutismCareApp(
        initializeServices: () async =>
            throw UnsupportedError('Test configuration unavailable'),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Account services unavailable'), findsOneWidget);
    await tap(tester, 'Retry');
    expect(find.text('Account services unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Restored authenticated parent bypasses onboarding and auth', (
    tester,
  ) async {
    final state = testState(auth: FakeAuthService(current: parent));
    await tester.pumpWidget(AutismCareApp(state: state));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Aisha'), findsOneWidget);
    expect(find.text('Sign In'), findsNothing);
    expect(find.text('Understand Early Signs'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
  testWidgets(
    'Login failure and reset email feedback; duplicate login blocked',
    (tester) async {
      final auth = FakeAuthService()
        ..failure = FirebaseAuthException(code: 'invalid-credential');
      final state = testState(auth: auth);
      await tester.pumpWidget(AutismCareApp(state: state));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await tap(tester, 'Skip');
      await tester.enterText(field('Email'), 'parent@example.com');
      await tester.enterText(field('Password'), 'password123');
      await tap(tester, 'Sign In');
      expect(find.text('The email or password is incorrect.'), findsOneWidget);
      auth.failure = null;
      await tap(tester, 'Forgot Password?');
      await tap(tester, 'Send reset email');
      expect(auth.resetCalls, 1);
      expect(find.textContaining('If an account exists'), findsOneWidget);
      await tap(tester, 'Done');
      auth.gate = Completer<void>();
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(auth.signInCalls, 2);
      expect(state.loggedIn, isFalse);
      auth.gate!.complete();
      await tester.pumpAndSettle();
      expect(state.loggedIn, isTrue);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  testWidgets(
    'Questionnaire progresses, keeps Back answers, retries and shows result',
    (tester) async {
      final store = FakeFirestoreService();
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
        aiInference: AIInferenceService(
          classifier: (CountingFixture()..severe = ScreeningDomain.social),
        ),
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
            theme: AppTheme.light,
            home: QuestionnaireScreen(
              sessionId: session.sessionId,
              childName: 'Ali',
            ),
          ),
        ),
      );
      expect(find.text('Question 1 of 40'), findsOneWidget);
      expect(find.text(ScreeningQuestions.notice), findsOneWidget);
      await tap(tester, 'Yes');
      expect(find.text('Question 2 of 40'), findsOneWidget);
      await tap(tester, 'Back');
      expect(find.text('Saved answer: Yes'), findsOneWidget);
      await tap(tester, 'No');
      store.sessionFailure = StateError('offline');
      await tap(tester, 'Yes');
      expect(find.text('Save not confirmed'), findsOneWidget);
      expect(state.hasUnconfirmedSave, isTrue);
      store.sessionFailure = null;
      await tap(tester, 'Retry save');
      expect(state.hasUnconfirmedSave, isFalse);
      for (var i = 2; i < 40; i++) {
        await tap(tester, 'No');
      }
      expect(find.text('Screening results'), findsWidgets);
      expect(find.text('Referral recommended'), findsOneWidget);
      expect(store.mlResults.values.single.isDomainML, true);
      expect(find.textContaining('Total:'), findsNothing);
      expect(
        find.textContaining('do not provide a medical diagnosis'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  testWidgets('Logout removes an open questionnaire route', (tester) async {
    final store = FakeFirestoreService();
    store.children['parent-a/child-a'] = testChild();
    final auth = FakeAuthService(current: parent);
    final state = testState(auth: auth, store: store);
    await tester.pumpWidget(AutismCareApp(state: state));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CareNavItem, 'Screening'));
    await tester.pumpAndSettle();
    await tap(tester, 'Start Screening');
    expect(find.text('Question 1 of 40'), findsOneWidget);
    auth.emit(null);
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 40'), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
