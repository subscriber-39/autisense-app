import 'package:autism_care_app/core/constants/app_strings.dart';
import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/screens/child_registration/child_registration_screen.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'phase_five_test.dart' show host;

ChildProfile _child(DateTime birth, {String id = 'child-a'}) => ChildProfile(
  id: id,
  parentId: parent.uid,
  fullName: 'Boundary Child',
  dateOfBirth: birth,
  gender: ChildGender.male,
  familyHistory: HistoryAnswer.unknown,
  previousDiagnosis: HistoryAnswer.no,
  primaryLanguage: ChildLanguage.english,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Build 20 accepts only 24 through 72 completed months', () {
    final today = DateTime(2026, 12, 3);
    final cases = <(String, DateTime, bool)>[
      ('1 year 11 months', DateTime(2024, 12, 4), false),
      ('2 years 0 months', DateTime(2024, 12, 3), true),
      ('4 years 6 months', DateTime(2022, 6, 3), true),
      ('6 years 0 months', DateTime(2020, 12, 3), true),
      ('6 years 1 month', DateTime(2020, 11, 3), false),
      ('6 years 11 months', DateTime(2020, 1, 3), false),
      ('7 years', DateTime(2019, 12, 3), false),
    ];
    for (final item in cases) {
      expect(ChildProfile.isEligible(item.$2, today), item.$3, reason: item.$1);
    }
    expect(
      AppStrings.ageError,
      'AutiSense supports children aged 2 years to 6 years.',
    );
  });

  test(
    'Invalid creation and edit are rejected without deleting records',
    () async {
      final now = DateTime.now();
      final store = FakeFirestoreService();
      final app = await signedInState(store: store);
      final valid = _child(DateTime(now.year - 4, now.month, now.day));
      await app.addChild(valid);
      await flush();
      final saved = store.children['${parent.uid}/${valid.id}']!;

      final tooOld = _child(DateTime(now.year - 7, now.month, now.day));
      await expectLater(app.addChild(tooOld), throwsArgumentError);
      await expectLater(app.updateChild(tooOld), throwsArgumentError);

      expect(store.children, hasLength(1));
      expect(
        store.children['${parent.uid}/${valid.id}']!.toMap(),
        saved.toMap(),
      );
      app.dispose();
    },
  );

  test(
    'Existing out-of-range profile is preserved but cannot start screening',
    () async {
      final now = DateTime.now();
      final legacy = _child(
        DateTime(now.year - 7, now.month, now.day),
        id: 'legacy-child',
      );
      final store = FakeFirestoreService()
        ..children['${parent.uid}/${legacy.id}'] = legacy;
      final app = await signedInState(store: store);
      await flush();

      expect(app.children.single.id, legacy.id);
      expect(store.children['${parent.uid}/${legacy.id}'], isNotNull);
      await expectLater(app.startScreening(), throwsArgumentError);
      expect(store.children['${parent.uid}/${legacy.id}'], isNotNull);
      app.dispose();
    },
  );

  testWidgets('DOB picker exposes only the supported calendar range', (
    tester,
  ) async {
    final app = await signedInState();
    await tester.pumpWidget(
      AppScope(state: app, child: host(const ChildRegistrationScreen())),
    );
    final dob = find.byWidgetPredicate(
      (widget) => widget is AppTextField && widget.label == 'Date of Birth',
    );
    await tester.tap(dob);
    await tester.pumpAndSettle();

    final dialog = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    final now = DateTime.now();
    expect(dialog.firstDate, ChildProfile.earliestEligibleBirthDate(now));
    expect(dialog.lastDate, ChildProfile.latestEligibleBirthDate(now));
    expect(ChildProfile.isEligible(dialog.firstDate, now), isTrue);
    expect(ChildProfile.isEligible(dialog.lastDate, now), isTrue);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
}
