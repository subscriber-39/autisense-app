import 'package:autism_care_app/widgets/brand_logo.dart';
import 'package:autism_care_app/widgets/navigation/app_bottom_nav.dart';

import 'fakes.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/main.dart';
import 'package:autism_care_app/widgets/app_text_field.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/screens/child_registration/child_registration_screen.dart';
import 'package:autism_care_app/state/app_state.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder field(String label) =>
    find.byWidgetPredicate((w) => w is AppTextField && w.label == label);

void main() {
  testWidgets('Splash, onboarding, validation, tabs and logout', (
    tester,
  ) async {
    final state = testState();
    await tester.pumpWidget(AutismCareApp(state: state));
    expect(find.byType(BrandLogo), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Understand Early Signs'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<AppLanguage>));
    await tester.pumpAndSettle();
    await tapText(tester, 'Urdu / اردو');
    expect(state.language, AppLanguage.urdu);
    // Locale now changes actual UI copy; keep this legacy auth-flow test in English.
    state.setLanguage(AppLanguage.english);
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
    expect(find.text('Simple Screening'), findsOneWidget);
    await tapText(tester, 'Continue');
    await tapText(tester, 'Get Started');
    await tapText(tester, 'Sign In');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(state.loggedIn, isFalse);
    await tester.enterText(field('Email'), 'parent@example.com');
    await tester.enterText(field('Password'), 'password123');
    await tapText(tester, 'Sign In');
    expect(state.loggedIn, isTrue);
    expect(find.text('Register Your Child'), findsOneWidget);
    for (final label in ['Screening', 'Progress', 'Referral', 'Settings']) {
      await tester.tap(find.widgetWithText(CareNavItem, label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tapText(tester, 'Log out');
    expect(state.loggedIn, isFalse);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(state.language, AppLanguage.english);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('Register validates name and matching passwords', (tester) async {
    await tester.pumpWidget(AutismCareApp(state: testState()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tapText(tester, 'Skip');
    await tapText(tester, 'Register');
    await tapText(tester, 'Create Account');
    expect(find.text('Enter your full name.'), findsOneWidget);
    await tester.enterText(field('Full Name'), 'Aisha');
    await tester.enterText(field('Email'), 'aisha@example.com');
    await tester.enterText(field('Password'), 'password123');
    await tester.enterText(field('Confirm Password'), 'different');
    await tapText(tester, 'Create Account');
    expect(find.text('Passwords must match.'), findsOneWidget);
    await tester.enterText(field('Confirm Password'), 'password123');
    await tapText(tester, 'Create Account');
    expect(find.text('Hello, Aisha'), findsOneWidget);
  });

  testWidgets(
    'Child form validates, preserves Back values and returns a profile',
    (tester) async {
      ChildProfile? result;
      final state = await signedInState();
      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await Navigator.push<ChildProfile>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ChildRegistrationScreen(),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tapText(tester, 'Open');
      await tapText(tester, 'Continue');
      expect(find.text('Enter your child’s full name.'), findsOneWidget);
      await tester.enterText(field('Child Full Name'), 'Ali');
      await tester.ensureVisible(field('Date of Birth'));
      await tester.tap(field('Date of Birth'));
      await tester.pumpAndSettle();
      await tapText(tester, 'OK');
      final expectedBirth = DateTime(
        DateTime.now().year - 3,
        DateTime.now().month,
        DateTime.now().day,
      );
      expect(
        tester.widget<AppTextField>(field('Date of Birth')).controller.text,
        contains('${expectedBirth.year}'),
      );
      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<ChildGender>),
      );
      await tester.tap(find.byType(DropdownButtonFormField<ChildGender>));
      await tester.pumpAndSettle();
      await tapText(tester, 'Male');
      await tapText(tester, 'Continue');
      await tapText(tester, 'Submit');
      expect(find.text('Please select an option.'), findsNWidgets(3));
      final history = find.byType(DropdownButtonFormField<HistoryAnswer>);
      await tester.ensureVisible(history.at(0));
      await tester.tap(history.at(0));
      await tester.pumpAndSettle();
      await tapText(tester, 'Unknown');
      await tester.ensureVisible(history.at(1));
      await tester.tap(history.at(1));
      await tester.pumpAndSettle();
      await tapText(tester, 'No');
      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<ChildLanguage>),
      );
      await tester.tap(find.byType(DropdownButtonFormField<ChildLanguage>));
      await tester.pumpAndSettle();
      await tapText(tester, 'Urdu');
      await tester.enterText(
        field('Known medical conditions (optional)'),
        'None reported',
      );
      await tapText(tester, 'Back');
      expect(find.text('Ali'), findsOneWidget);
      await tapText(tester, 'Continue');
      expect(find.text('None reported'), findsOneWidget);
      await tapText(tester, 'Submit');
      expect(result?.fullName, 'Ali');
      expect(result?.dateOfBirth, expectedBirth);
      expect(state.children.single.dateOfBirth, expectedBirth);
      expect(result?.primaryLanguage, ChildLanguage.urdu);
      expect(result?.familyHistory, HistoryAnswer.unknown);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Onboarding fits a narrow phone with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(AutismCareApp(state: testState()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Skip');
    expect(tester.takeException(), isNull);
  });
}
