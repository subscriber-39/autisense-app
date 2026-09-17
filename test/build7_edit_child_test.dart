import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/screens/child_registration/child_registration_screen.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/widgets/app_text_field.dart';
import 'package:autism_care_app/widgets/profile_photo_editor.dart';
import 'package:autism_care_app/widgets/primary_button.dart';
import 'package:autism_care_app/widgets/info_card.dart';
import 'package:autism_care_app/widgets/cards/child_profile_card.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';

import 'fakes.dart';
import 'client_reconciliation_test.dart' show rubricFixture;
import 'client_feedback_build5_test.dart' show picture;
import 'phase_five_test.dart' show host;

ChildProfile editProfile(ChildProfile child, Map<String, dynamic> changes) =>
    ChildProfile.fromMap({...child.toMap(), ...changes});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Name DOB gender update preserves child ID, history, other child and immutable metadata', () async {
    final store = FakeFirestoreService();
    final app = await signedInState(store: store);
    final child = testChild();
    await app.addChild(child);
    await app.addChild(testChild(id: 'child-b'));
    app.selectChild(child.id);
    await flush();
    final session = rubricFixture([8, 0, 0, 0]);
    await store.saveSession(session);
    await flush();
    final history = session.toMap(),
        other = store.children['parent-a/child-b']!.toMap();
    await app.updateChild(
      editProfile(child, {
        'fullName': 'Updated child',
        'dateOfBirth': Timestamp.fromDate(
          DateTime(DateTime.now().year - 4, 2, 3),
        ),
        'gender': 'female',
      }),
    );
    expect(app.selectedChild!.id, child.id);
    expect(app.selectedChild!.fullName, 'Updated child');
    expect(app.selectedChild!.gender, ChildGender.female);
    expect(app.selectedChild!.dateOfBirth.year, DateTime.now().year - 4);
    expect(app.selectedChild!.createdAt, child.createdAt);
    expect(store.sessions[session.sessionId]!.toMap(), history);
    expect(store.children['parent-a/child-b']!.toMap(), other);
    app.dispose();
  });
  test(
    'Edit rejects wrong owner, missing child, empty name, and age outside 2–6',
    () async {
      final app = await signedInState();
      final child = testChild();
      await app.addChild(child);
      await flush();
      for (final fields in <Map<String, dynamic>>[
        {'parentId': 'other-parent'},
        {'id': 'missing'},
        {'fullName': ''},
        {'dateOfBirth': Timestamp.fromDate(DateTime(DateTime.now().year - 1))},
        {'dateOfBirth': Timestamp.fromDate(DateTime(DateTime.now().year - 7))},
      ]) {
        await expectLater(
          app.updateChild(editProfile(child, fields)),
          throwsA(anyOf(isA<ArgumentError>(), isA<StateError>())),
        );
      }
      app.dispose();
    },
  );
  for (final locale in ['en', 'ur']) {
    testWidgets(
      'Edit card and form fit 360dp large text $locale, year visible, no Delete',
      (tester) async {
        final directory = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('autisense-edit-'),
        ))!;
        final app = AppState(
          authService: FakeAuthService(current: parent),
          store: FakeFirestoreService(),
          photoDirectory: () async => directory,
        );
        app.start();
        await flush();
        await app.addChild(testChild());
        await flush();
        tester.view.physicalSize = const Size(360, 850);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          AppScope(
            state: app,
            child: host(
              ChildProfileCard(onAdd: () {}),
              locale: Locale(locale),
              dark: locale == 'ur',
            ),
          ),
        );
        final label = CareLocalizations(Locale(locale)).text('Edit Child');
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        final dob = find.byWidgetPredicate(
          (w) => w is AppTextField && w.label == 'Date of Birth',
        );
        expect(
          tester.widget<AppTextField>(dob).controller.text,
          contains('${DateTime.now().year - 3}'),
        );
        expect(find.text('Delete Child'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        app.dispose();
        await tester.runAsync(() => directory.delete(recursive: true));
      },
    );
  }
}

// Native image/file replacement is verified on the Android target.
void registerNativeEditChildTest() {
  testWidgets(
    'Edit form saves changed name DOB gender and photo add/replace/remove under same ID',
    (tester) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('autisense-edit-photo-'),
      ))!;
      final store = FakeFirestoreService();
      final app = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
        photoDirectory: () async => directory,
      );
      app.start();
      await flush();
      await app.addChild(testChild());
      await flush();
      final image = await tester.runAsync(() => picture(Colors.blue));
      final replacement = await tester.runAsync(() => picture(Colors.red));
      for (final photo in [image, replacement, null]) {
        await tester.pumpWidget(
          AppScope(
            state: app,
            child: host(
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ChildRegistrationScreen(editing: app.selectedChild),
                    ),
                  ),
                  child: const Text('open edit'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open edit'));
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();
        final name = find.byWidgetPredicate(
          (w) => w is AppTextField && w.label == 'Child Full Name',
        );
        await tester.enterText(name, 'Updated child');
        final dob = find.byWidgetPredicate(
          (w) => w is AppTextField && w.label == 'Date of Birth',
        );
        await tester.tap(dob);
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(DatePickerDialog)))
            .pop(DateTime(DateTime.now().year - 4, 3, 2));
        await tester.pumpAndSettle();
        final gender = find.byKey(const ValueKey('Gender'));
        tester.widget<DropdownButtonFormField<ChildGender>>(gender).onChanged!(
          ChildGender.female,
        );
        tester
            .widget<ProfilePhotoEditor>(find.byType(ProfilePhotoEditor))
            .onChanged(photo);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save changes'));
        final save = tester
            .widget<PrimaryButton>(find.byType(PrimaryButton))
            .onPressed!;
        await tester.runAsync(save as Future<void> Function());
        await tester.pumpAndSettle();
        expect(
          find.byType(ChildRegistrationScreen),
          findsNothing,
          reason: tester
              .widgetList<InfoCard>(find.byType(InfoCard))
              .map((c) => c.message)
              .join(' / '),
        );
        expect(app.selectedChild!.id, 'child-a');
        expect(app.selectedChild!.fullName, 'Updated child');
        expect(app.selectedChild!.gender, ChildGender.female);
        expect(
          app.selectedChild!.dateOfBirth,
          DateTime(DateTime.now().year - 4, 3, 2),
        );
        final saved = await tester.runAsync(
          () => app.photos.read(parent.uid, 'child-a'),
        );
        expect(saved, photo == null ? isNull : isNotNull);
        expect(store.children.length, 1);
        await tester.pumpWidget(const SizedBox());
      }
      app.dispose();
      await tester.runAsync(() => directory.delete(recursive: true));
    },
  );
}
