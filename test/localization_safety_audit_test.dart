import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/services/project_screening_rubric.dart';
import 'package:autism_care_app/screens/auth/auth_screen.dart';
import 'package:autism_care_app/screens/child_registration/child_registration_screen.dart';
import 'package:autism_care_app/screens/home/home_screen.dart';
import 'package:autism_care_app/screens/progress/progress_screen.dart';
import 'package:autism_care_app/screens/settings/settings_screen.dart';
import 'package:autism_care_app/screens/screening/screening_screen.dart';
import 'package:autism_care_app/screens/screening/questionnaire_screen.dart';
import 'package:autism_care_app/screens/screening/screening_result_screen.dart';
import 'package:autism_care_app/support/screens/assessment_screen.dart';
import 'package:autism_care_app/support/screens/exercise_screen.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/support/widgets/support_scope.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/widgets/primary_button.dart';

import 'fakes.dart';
import 'phase_four_test.dart' show MemorySupportRepository, cycleFixture;
import 'client_reconciliation_test.dart' show rubricFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('All catalog placeholders match, including multiplicity', () {
    final en =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
    final ur =
        jsonDecode(File('lib/l10n/app_ur.arb').readAsStringSync()) as Map;
    List<String> tokens(String s) =>
        RegExp(r'\{\w+\}').allMatches(s).map((m) => m[0]!).toList()..sort();
    for (final key in en.keys.where((k) => !k.startsWith('@'))) {
      expect(ur[key], isA<String>(), reason: key);
      expect(tokens(ur[key]), tokens(en[key]), reason: key);
    }
  });
  test('Missing copy falls back; interpolation preserves literal values', () {
    const ur = CareLocalizations(Locale('ur'));
    expect(
      ur.text('Unreviewed source sentence.'),
      'Unreviewed source sentence.',
    );
    expect(
      ur.text('Domain {number} of 4 · 2 of 10'),
      'شعبہ {number} از 4 · سوال 2 از 10',
    );
    expect(ur.text('Saved answer: Yes'), 'محفوظ جواب: ہاں');
    expect(ur.text('Saved answer: No'), 'محفوظ جواب: نہیں');
    expect(const CareLocalizations(Locale('en')).text('Retry'), 'Retry');
  });
  for (final locale in ['en', 'ur']) {
    test(
      '$locale retains authoritative 40 questions, ordering and Severe override',
      () {
        final copy = CareLocalizations(Locale(locale));
        expect(ScreeningQuestions.version, 'autisense_screening_10x4_v1');
        expect(ScreeningQuestions.all.length, 40);
        for (var i = 0; i < 40; i++) {
          final q = ScreeningQuestions.all[i];
          expect(q.number, i + 1);
          expect(q.domain.index, i ~/ 10);
          expect(copy.text(q.text), q.text);
        }
        for (var domain = 0; domain < 4; domain++) {
          final result = ProjectScreeningRubric.score(
            rubricFixture(List.generate(4, (i) => i == domain ? 8 : 0)),
          );
          expect(result.referral, true);
          expect(result.total, 8);
        }
      },
    );
  }
  for (final scale in [1.0, 2.0]) {
    for (final screen in [
      'auth',
      'child',
      'home',
      'intro',
      'progress',
      'settings',
      'intervention',
      'assessment',
      'questionnaire',
      'results',
    ]) {
      testWidgets('Urdu RTL $screen at 360dp and ${scale}x text', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final store = FakeFirestoreService()
          ..children['parent-a/child-a'] = testChild();
        store.sessions['fixture'] = rubricFixture([8, 0, 0, 0])
            .copyWith(isComplete: false, currentQuestionIndex: 0);
        final app = await signedInState(store: store);
        final cycle = cycleFixture(zone: 'UTC');
        final controller = SupportController(
          repository: MemorySupportRepository(),
          parentId: 'p',
          childId: 'c',
        )..data = SupportSnapshot(cycles: [cycle]);
        final Widget child = switch (screen) {
          'auth' => const AuthScreen(),
          'child' => const ChildRegistrationScreen(),
          'home' => Scaffold(body: HomeScreen(onNavigate: (_) {})),
          'intro' => const Scaffold(body: ScreeningScreen()),
          'progress' => const Scaffold(body: ProgressScreen()),
          'settings' => const Scaffold(body: SettingsScreen()),
          'intervention' => const ExerciseScreen(),
          'questionnaire' => const QuestionnaireScreen(
            sessionId: 'fixture',
            childName: 'Test name',
          ),
          'results' => ScreeningResultScreen(
            session: rubricFixture([8, 0, 0, 0]),
            childName: 'Test name',
          ),
          _ => AssessmentScreen(cycle: cycle),
        };
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ur'),
            supportedLocales: const [Locale('en'), Locale('ur')],
            localizationsDelegates: const [
              CareLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: scale == 2 ? AppTheme.dark : AppTheme.light,
            home: AppScope(
              state: app,
              child: SupportScope(controller: controller, child: child),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          Directionality.of(tester.element(find.byWidget(child))),
          TextDirection.rtl,
        );
        expect(tester.takeException(), isNull);
        if (screen == 'questionnaire') {
          expect(find.text(ScreeningQuestions.all.first.text), findsOneWidget);
          expect(
            tester
                .widget<Text>(find.text(ScreeningQuestions.all.first.text))
                .textDirection,
            TextDirection.ltr,
          );
          expect(find.text('ہاں'), findsOneWidget);
        }
        if (screen == 'assessment') {
          expect(
            tester
                .widget<PrimaryButton>(find.byType(PrimaryButton).first)
                .onPressed,
            isNull,
          );
          expect(find.text('1. ${developmentQuestions.first}'), findsOneWidget);
          expect(
            tester
                .widget<Text>(find.text('1. ${developmentQuestions.first}'))
                .textDirection,
            TextDirection.ltr,
          );
        }
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        app.dispose();
      });
    }
  }
}
