import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/support/screens/personalized_routine_screen.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/app_open_streak.dart';
import 'package:autism_care_app/widgets/delete_child_action.dart';

import '../test/personalized_fixture.dart';
import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<void> waitFor(WidgetTester t, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsOneWidget);
  }

  const owner = 'build13-native/child-a';
  final store = PersonalizedRoutineStore();
  const restart = bool.fromEnvironment('BUILD12_RESTART_CHECK');
  testWidgets(
    restart ? 'Build13 new-process offline snapshot/follow-up restore' : 'Build13 automatic child routine: 15 calendar days, green/amber, focused follow-up',
    (t) async {
      if (restart) {
        final r = (await store.load(owner)).single;
        expect(r.complete, true);
        expect(r.followUp!['answers'], {'motor_02': false});
        expect(r.completedActivities, 14);
        expect(r.finished['2']['status'], 'with_skips');
        await t.pumpWidget(
          host(
            PersonalizedRoutineCard(
              owner: owner,
              store: store,
              clock: () => DateTime(2026, 5, 15),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('View 15-Day Follow-Up'));
        await t.tap(find.text('View 15-Day Follow-Up'));
        await t.pumpAndSettle();
        expect(find.text('Response unchanged'), findsOneWidget);
        return;
      }
      for (final scope in [owner, 'build13-native/child-b']) {
        final f = await store.file(scope);
        if (await f.exists()) await f.delete();
      }
      var now = DateTime(2026, 5, 1);
      await t.pumpWidget(
        host(
          PersonalizedRoutineCard(
            owner: owner,
            baselines: [
              personalizedFixture(
                parent: 'build13-native',
                child: 'child-a',
                flags: {'motor_02'},
              ),
              personalizedFixture(
                parent: 'build13-native',
                child: 'child-b',
                flags: {'speech_05'},
              ),
            ],
            store: store,
            clock: () => now,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Start 15-day cycle'));
      await t.pumpAndSettle();
      expect(find.text('Choose or change activities'), findsNothing);
      expect(find.text('Day 1 of 15'), findsOneWidget);
      final initial = (await store.load(owner)).single.snapshot.toString();
      for (var d = 1; d <= 15; d++) {
        now = DateTime(2026, 5, d);
        if (d > 1) {
          final r = (await store.load(owner)).single;
          await t.pumpWidget(
            host(
              PersonalizedRoutineScreen(
                key: UniqueKey(),
                owner: owner,
                routine: r,
                store: store,
                clock: () => now,
                onReferral: () {},
              ),
            ),
          );
          await t.pumpAndSettle();
        }
        expect(find.text('Day $d of 15'), findsOneWidget);
        await t.ensureVisible(find.text('Finish Day and Continue'));
        expect(
          t
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Finish Day and Continue'),
              )
              .onPressed,
          isNull,
        );
        await t.ensureVisible(find.text('Follow the Walking Path'));
        await t.tap(find.text('Follow the Walking Path'));
        await t.pumpAndSettle();
        expect(
          find.text(
            'Does your child walk without noticeable difficulty for their age?',
          ),
          findsOneWidget,
        );
        final status = d == 2 ? 'Skipped' : 'Participated';
        await t.ensureVisible(find.text('Record participation'));
        await t.tap(find.text('Record participation'));
        await t.pumpAndSettle();
        expect(
          t
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Save participation'),
              )
              .onPressed,
          isNull,
        );
        await t.ensureVisible(find.text(status));
        await t.tap(find.text(status));
        await t.enterText(find.byType(TextField), 'Synthetic day $d');
        FocusManager.instance.primaryFocus?.unfocus();
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        await t.pumpAndSettle();
        final saveParticipation = find.widgetWithText(
          FilledButton,
          'Save participation',
        );
        await t.ensureVisible(saveParticipation);
        await t.pumpAndSettle();
        for (
          var i = 0;
          i < 5 && saveParticipation.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -180));
          await t.pumpAndSettle();
        }
        expect(saveParticipation.hitTestable(), findsOneWidget);
        await t.tap(saveParticipation.hitTestable());
        final confirmation = find.text('Participation saved');
        for (var i = 0; i < 100 && confirmation.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(confirmation, findsWidgets);
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Finish Day and Continue'));
        await t.tap(find.text('Finish Day and Continue'));
        await t.pumpAndSettle();
        for (var i = 0; i < 100; i++) {
          if ((await store.load(owner)).single.finished.containsKey('$d')) {
            break;
          }
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.pumpAndSettle();
        final heading = find.text(
          d < 15 ? 'Day ${d + 1} of 15' : 'Day 15 of 15',
        );
        if (heading.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            heading,
            -150,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await waitFor(t, heading);
        final chip = t.widget<ActionChip>(
          find.byKey(ValueKey('routine-day-$d')),
        );
        expect(
          chip.backgroundColor,
          d == 2 ? Colors.amber.shade100 : Colors.green.shade100,
        );
      }
      final r = (await store.load(owner)).single;
      expect(r.snapshot.toString(), initial);
      expect(r.complete, true);
      expect(r.completedActivities, 14);
      final review = find.widgetWithText(
        FilledButton,
        'Review Your Child’s Progress',
      );
      await t.ensureVisible(review);
      await t.pumpAndSettle();
      for (var i = 0; i < 5 && review.hitTestable().evaluate().isEmpty; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -180));
        await t.pumpAndSettle();
      }
      expect(review.hitTestable(), findsOneWidget);
      await t.tap(review.hitTestable());
      await t.pumpAndSettle();
      expect(
        find.text(
          'Does your child walk without noticeable difficulty for their age?',
        ),
        findsOneWidget,
      );
      expect(find.byType(ChoiceChip), findsNWidgets(2));
      await t.tap(find.byKey(const ValueKey('motor_02-false')));
      await t.enterText(find.byType(TextField), 'Synthetic observation');
      FocusManager.instance.primaryFocus?.unfocus();
      await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Save follow-up'));
      await t.tap(find.text('Save follow-up'));
      await waitFor(t, find.text('Questions reviewed: 1'));
      await t.pumpAndSettle();
      expect(find.text('Activities completed: 14'), findsOneWidget);
      expect(find.text('Questions reviewed: 1'), findsOneWidget);
      expect(find.text('Responses unchanged: 1'), findsOneWidget);
      expect(
        find.textContaining('Some developmental concerns are still present.'),
        findsOneWidget,
      );
      final b = await store.start(
        'build13-native/child-b',
        personalizedFixture(
          parent: 'build13-native',
          child: 'child-b',
          flags: {'speech_05', 'social_02'},
        ),
        await ClientActivityCatalog.load(),
        now,
      );
      expect(b.snapshot['activityIds'], ['social-q2', 'speech-q5']);
      expect(b.receipts, isEmpty);
      final streak = AppOpenStreakStore();
      expect(
        await streak.record('build13-native-streak', DateTime(2026, 5, 1)),
        greaterThanOrEqualTo(1),
      );
      await t.pumpWidget(const SizedBox());
    },
  );
  if (!restart) {
    for (final mode in ['360', '390', '430', 'dark', 'rtl', 'large']) {
      testWidgets('Build13 routine and consent responsive $mode', (t) async {
        t.view.physicalSize = Size(double.tryParse(mode) ?? 360, 800);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = mode == 'large' ? 2 : 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final r = (await store.load(owner)).single;
        await t.pumpWidget(
          host(
            PersonalizedRoutineScreen(
              owner: owner,
              routine: r,
              store: store,
              clock: () => DateTime(2026, 5, 15),
              onReferral: () {},
            ),
            dark: mode == 'dark',
            locale: Locale(mode == 'rtl' ? 'ur' : 'en'),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.pumpWidget(
          host(
            DeleteChildAction(
              name: 'Synthetic long child profile name',
              onDelete: () async {},
            ),
            dark: mode == 'dark',
            locale: Locale(mode == 'rtl' ? 'ur' : 'en'),
          ),
        );
        await t.tap(find.byType(IconButton));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.tap(find.byType(TextButton).first);
        await t.pumpAndSettle();
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
