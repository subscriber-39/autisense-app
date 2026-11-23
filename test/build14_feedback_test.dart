import 'dart:io';

import 'package:autism_care_app/screens/home/home_screen.dart';
import 'package:autism_care_app/screens/referral/referral_screen.dart';
import 'package:autism_care_app/screens/screening/questionnaire_screen.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';
import 'package:autism_care_app/support/screens/personalized_routine_screen.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/widgets/screening_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'personalized_fixture.dart';
import 'phase_five_test.dart' show host;

Future<Map<String, dynamic>> motorQ2() async =>
    (await ClientActivityCatalog.load()).singleWhere(
      (item) => item['id'] == 'motor-q2',
    );

class _StaticRoutineStore extends PersonalizedRoutineStore {
  _StaticRoutineStore(this.cycles);
  final List<PersonalizedRoutine> cycles;

  @override
  Future<List<PersonalizedRoutine>> load(String owner) async => cycles;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Save Participation awaits readback, closes detail and preserves empty notes',
    (tester) async {
      Map<String, dynamic>? persisted;
      final item = {...await motorQ2(), 'videoAsset': null};
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClientActivityDetail(
                      item: item,
                      owner: 'parent-a/child-a',
                      participationLoader: () async => persisted,
                      participationSaver: (status, comfort, notes) async {
                        persisted = {
                          'participation': status,
                          'comfort': comfort,
                          'notes': notes,
                        };
                      },
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final participated = find.widgetWithText(ChoiceChip, 'Participated');
      await tester.ensureVisible(participated);
      await tester.tap(participated);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(participated).selected, true);
      final save = find.widgetWithText(FilledButton, 'Save participation');
      await tester.ensureVisible(save);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.pump();
      expect(persisted, {
        'participation': 'Participated',
        'comfort': 'Uncertain',
        'notes': '',
      });
      expect(find.text('Open'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed participation save keeps choices and long notes for retry',
    (tester) async {
      const note = 'A safe parent observation that must remain after failure.';
      await tester.pumpWidget(
        host(
          ClientActivityDetail(
            item: {...await motorQ2(), 'videoAsset': null},
            owner: 'parent-a/child-a',
            participationLoader: () async => null,
            participationSaver: (_, _, _) async => throw StateError('offline'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Skipped'));
      await tester.tap(find.text('Skipped'));
      await tester.enterText(find.byType(TextField), note);
      await tester.ensureVisible(find.text('Save participation'));
      await tester.tap(find.text('Save participation'));
      await tester.pumpAndSettle();
      expect(
        find.text('Participation could not save. Please retry.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Skipped'))
            .selected,
        true,
      );
      expect(find.text(note), findsOneWidget);
      expect(find.text('Save participation'), findsOneWidget);
    },
  );

  test('Routine record readback enables finish, persists status and isolates child', () async {
    final directory = await Directory.systemTemp.createTemp('build14-routine-');
    addTearDown(() => directory.delete(recursive: true));
    final store = PersonalizedRoutineStore(directory: () async => directory);
    final now = DateTime(2026, 5, 1);
    var routine = await store.start(
      'parent-a/child-a',
      personalizedFixture(
        parent: 'parent-a',
        child: 'child-a',
        flags: {'motor_02'},
      ),
      await ClientActivityCatalog.load(),
      now,
    );
    expect(routine.canFinish(1, now), false);
    routine = await store.record(
      'parent-a/child-a',
      routine.id,
      1,
      'motor-q2',
      status: 'Participated',
      comfort: 'Comfortable',
      notes: '',
      now: now,
    );
    expect(routine.record(1, 'motor-q2')?['notes'], '');
    expect(routine.canFinish(1, now), true);
    routine = await store.finish('parent-a/child-a', routine.id, 1, now);
    final restored = (await PersonalizedRoutineStore(
      directory: () async => directory,
    ).load('parent-a/child-a')).single;
    expect(restored.finished['1']['status'], 'completed');
    expect(await store.load('parent-a/child-b'), isEmpty);
  });

  testWidgets(
    'Home removes Archive and both screening actions open same flow',
    (tester) async {
      final store = FakeFirestoreService()
        ..children['parent-a/child-a'] = testChild();
      final app = await signedInState(store: store);
      await tester.pumpWidget(
        AppScope(
          state: app,
          child: host(HomeScreen(onNavigate: (_) {})),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Archive Child'), findsNothing);

      final cardAction = find.descendant(
        of: find.byType(ScreeningSummary),
        matching: find.text('Start Screening'),
      );
      await tester.ensureVisible(cardAction);
      await tester.tap(cardAction);
      await tester.pumpAndSettle();
      expect(find.byType(QuestionnaireScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      final quickAction = find.text('Resume Screening').last;
      await tester.ensureVisible(quickAction);
      await tester.tap(quickAction);
      await tester.pumpAndSettle();
      expect(find.byType(QuestionnaireScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );

  testWidgets('Earlier routines is absent and referral route returns', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        PersonalizedRoutineCard(
          owner: 'parent-a/child-a',
          store: _StaticRoutineStore(const []),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Earlier parent-selected routines'), findsNothing);
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => routineReferral(context),
            child: const Text('View Referral Options'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Referral Options'));
    await tester.pumpAndSettle();
    expect(find.byType(ReferralScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('View Referral Options'), findsOneWidget);
  });
}
