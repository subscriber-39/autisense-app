import 'package:autism_care_app/core/l10n/app_localizations.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/support/screens/personalized_routine_screen.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';

import 'phase_five_test.dart' show host;
import 'personalized_fixture.dart';

class _SnapshotStore extends PersonalizedRoutineStore {
  _SnapshotStore(this.snapshot);
  PersonalizedRoutine snapshot;
  @override
  Future<List<PersonalizedRoutine>> load(String owner) async => [snapshot];

  @override
  Future<PersonalizedRoutine> record(
    String owner,
    String id,
    int day,
    String activity, {
    required String status,
    required String comfort,
    required String notes,
    required DateTime now,
  }) async {
    final map = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(snapshot.toMap())),
    );
    map['receipts']['$day/$activity'] = {
      'parentId': snapshot.snapshot['parentId'],
      'childId': snapshot.snapshot['childId'],
      'cycleId': id,
      'day': day,
      'activityId': activity,
      'status': status,
      'comfort': comfort,
      'notes': notes,
      'recordedAt': now.toUtc().toIso8601String(),
      'completedAt': status == 'Participated'
          ? now.toUtc().toIso8601String()
          : null,
    };
    return snapshot = PersonalizedRoutine.fromMap(map);
  }

  @override
  Future<PersonalizedRoutine> finish(
    String owner,
    String id,
    int day,
    DateTime now,
  ) async {
    final map = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(snapshot.toMap())),
    );
    map['finished']['$day'] = {
      'status':
          snapshot
              .activities(day)
              .every(
                (activity) =>
                    snapshot.record(day, activity)?['status'] == 'Participated',
              )
          ? 'completed'
          : 'with_skips',
      'finishedAt': now.toUtc().toIso8601String(),
    };
    return snapshot = PersonalizedRoutine.fromMap(map);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Build13 viewed day stays synchronized while earlier day is overdue',
    (t) async {
      final dir = (await t.runAsync(
        () => Directory.systemTemp.createTemp('routine-overdue-'),
      ))!;
      addTearDown(() => dir.delete(recursive: true));
      final store = PersonalizedRoutineStore(directory: () async => dir);
      final r = (await t.runAsync(() async {
        final r = await store.start(
          'p/a',
          personalizedFixture(flags: {'motor_02'}),
          await ClientActivityCatalog.load(),
          DateTime(2026, 5, 1),
        );
        return store.record(
          'p/a',
          r.id,
          1,
          'motor-q2',
          status: 'Offered',
          comfort: 'Uncertain',
          notes: '',
          now: DateTime(2026, 5, 3),
        );
      }))!;
      await t.pumpWidget(
        host(
          PersonalizedRoutineScreen(
            owner: 'p/a',
            routine: r,
            store: _SnapshotStore(r),
            clock: () => DateTime(2026, 5, 3),
          ),
        ),
      );
      for (
        var i = 0;
        i < 20 && find.text('Day 15 of 15').evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.ensureVisible(find.byKey(const ValueKey('routine-day-3')));
      await t.tap(find.byKey(const ValueKey('routine-day-3')));
      await t.pumpAndSettle();
      t.widget<ListView>(find.byType(ListView)).controller!.jumpTo(0);
      await t.pumpAndSettle();
      expect(find.text('Day 3 of 15'), findsOneWidget);
      expect(find.text('Next unfinished: Day 1'), findsOneWidget);
      expect(find.text('Activities for Day 3'), findsOneWidget);
      final selected = t.widget<ActionChip>(
        find.byKey(const ValueKey('routine-day-3')),
      );
      expect(selected.side?.width, 2);
      await t.tap(find.text('Go to unfinished Day 1'));
      await t.pumpAndSettle();
      expect(find.text('Day 1 of 15'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Finish Day and Continue'), 150);
      expect(
        t
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Finish Day and Continue'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Participation response needed'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final mode in ['360', '390', '430', 'dark', 'rtl', 'large']) {
    testWidgets(
      'Personalized day colors, no manual edits and accessible layout $mode',
      (t) async {
        final dir = (await t.runAsync(
          () => Directory.systemTemp.createTemp('routine-widget-'),
        ))!;
        addTearDown(() => dir.delete(recursive: true));
        final store = PersonalizedRoutineStore(directory: () async => dir);
        final now = DateTime(2026, 5, 1);
        final r = await t.runAsync(() async {
          var v = await store.start(
            'p/a',
            personalizedFixture(flags: {'motor_02'}),
            await ClientActivityCatalog.load(),
            now,
          );
          await store.record(
            'p/a',
            v.id,
            1,
            'motor-q2',
            status: 'Participated',
            comfort: 'Comfortable',
            notes: '',
            now: now,
          );
          v = await store.finish('p/a', v.id, 1, now);
          await store.record(
            'p/a',
            v.id,
            2,
            'motor-q2',
            status: 'Skipped',
            comfort: 'Uncertain',
            notes: 'rest',
            now: DateTime(2026, 5, 2),
          );
          return store.finish('p/a', v.id, 2, DateTime(2026, 5, 2));
        });
        t.view.physicalSize = Size(double.tryParse(mode) ?? 360, 800);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = mode == 'large' ? 2 : 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(
          host(
            PersonalizedRoutineScreen(
              owner: 'p/a',
              routine: r!,
              store: _SnapshotStore(r),
              clock: () => DateTime(2026, 5, 3),
              onReferral: () {},
            ),
            dark: mode == 'dark',
            locale: Locale(mode == 'rtl' ? 'ur' : 'en'),
          ),
        );
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.byKey(const ValueKey('routine-day-1')),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        final green = t.widget<ActionChip>(
          find.byKey(const ValueKey('routine-day-1')),
        );
        final amber = t.widget<ActionChip>(
          find.byKey(const ValueKey('routine-day-2')),
        );
        final current = t.widget<ActionChip>(
          find.byKey(const ValueKey('routine-day-3')),
        );
        expect(
          green.backgroundColor,
          mode == 'dark' ? Colors.green.shade900 : Colors.green.shade100,
        );
        expect(
          amber.backgroundColor,
          mode == 'dark' ? Colors.orange.shade900 : Colors.amber.shade100,
        );
        expect(current.backgroundColor, isNot(green.backgroundColor));
        final futureDay = find.byKey(const ValueKey('routine-day-15'));
        for (
          var i = 0;
          i < 20 && futureDay.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
        expect(futureDay.hitTestable(), findsOneWidget);
        await t.tap(futureDay.hitTestable());
        await t.pumpAndSettle();
        expect(
          t
              .widget<ActionChip>(find.byKey(const ValueKey('routine-day-15')))
              .backgroundColor,
          isNot(current.backgroundColor),
          reason: 'Viewing an upcoming day must not turn it current blue',
        );
        t.widget<ListView>(find.byType(ListView)).controller!.jumpTo(0);
        await t.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is AppText && w.data == 'Day 15 of 15',
          ),
          findsOneWidget,
        );
        expect(find.text('Choose or change activities'), findsNothing);
        expect(find.text('Choose activities'), findsNothing);
        await t.scrollUntilVisible(
          find.text('Finish Day and Continue'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          t
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Finish Day and Continue'),
              )
              .onPressed,
          isNull,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Follow-up displays exact frozen subset and comparison without ML result',
    (t) async {
      final dir = (await t.runAsync(
        () => Directory.systemTemp.createTemp('followup-widget-'),
      ))!;
      addTearDown(() => dir.delete(recursive: true));
      final store = PersonalizedRoutineStore(directory: () async => dir);
      final r = await t.runAsync(() async {
        var r = await store.start(
          'p/a',
          personalizedFixture(),
          await ClientActivityCatalog.load(),
          DateTime(2026, 5, 1),
        );
        for (var d = 1; d <= 15; d++) {
          await store.record(
            'p/a',
            r.id,
            d,
            'social-q2',
            status: 'Skipped',
            comfort: 'Uncertain',
            notes: '',
            now: DateTime(2026, 5, d),
          );
          r = await store.finish('p/a', r.id, d, DateTime(2026, 5, d));
        }
        return store.followUp(
          'p/a',
          r.id,
          {'social_02': true},
          'Observation',
          DateTime(2026, 5, 15),
        );
      });
      await t.pumpWidget(
        host(
          RoutineFollowUpScreen(
            owner: 'p/a',
            routine: r!,
            store: store,
            onReferral: () {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Does your child smile back when you smile at them?'),
        findsOneWidget,
      );
      expect(find.text('Response changed'), findsOneWidget);
      expect(find.text('Activities completed: 0'), findsOneWidget);
      expect(find.text('Questions reviewed: 1'), findsOneWidget);
      expect(find.text('Responses changed: 1'), findsOneWidget);
      expect(find.text('Responses unchanged: 0'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Eligible Day 15 sensory activity saves and unlocks full assessment',
    (t) async {
      final dir = (await t.runAsync(
        () => Directory.systemTemp.createTemp('routine-day15-'),
      ))!;
      addTearDown(() => dir.delete(recursive: true));
      final store = PersonalizedRoutineStore(directory: () async => dir);
      const owner = 'p/day15-child';
      var routine = (await t.runAsync(() async {
        var value = await store.start(
          owner,
          personalizedFixture(
            parent: 'p',
            child: 'day15-child',
            flags: {'motor_07'},
          ),
          await ClientActivityCatalog.load(),
          DateTime(2026, 11, 16),
        );
        for (var day = 1; day < 15; day++) {
          final date = DateTime(2026, 11, 15 + day);
          await store.record(
            owner,
            value.id,
            day,
            value.activities(day).single,
            status: 'Participated',
            comfort: 'Comfortable',
            notes: '',
            now: date,
          );
          value = await store.finish(owner, value.id, day, date);
        }
        return value;
      }))!;
      final uiStore = _SnapshotStore(routine);
      await t.pumpWidget(
        host(
          PersonalizedRoutineScreen(
            owner: owner,
            routine: routine,
            store: uiStore,
            clock: () => DateTime(2026, 11, 30),
          ),
        ),
      );
      for (
        var i = 0;
        i < 20 && find.text('Day 15 of 15').evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Day 15 of 15'), findsOneWidget);
      for (
        var i = 0;
        i < 50 && find.text('Child-Led Sensory Exploration').evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.ensureVisible(find.text('Child-Led Sensory Exploration'));
      await t.tap(find.text('Child-Led Sensory Exploration'));
      for (
        var i = 0;
        i < 20 && find.text('Record participation').evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Record participation'), findsOneWidget);
      for (
        var i = 0;
        i < 20 &&
            find
                .byKey(const ValueKey('restoring-participation'))
                .evaluate()
                .isNotEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.ensureVisible(find.text('Participated'));
      await t.tap(find.text('Participated'));
      await t.pump();
      final save = find.widgetWithText(FilledButton, 'Save participation');
      await t.ensureVisible(save);
      expect(t.widget<FilledButton>(save).onPressed, isNotNull);
      await t.tap(save);
      for (
        var i = 0;
        i < 20 && find.text('Participation saved').evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      routine = uiStore.snapshot;
      expect(routine.record(15, 'motor-q7')?['status'], 'Participated');
      await t.ensureVisible(find.text('Finish Day and Continue'));
      final finish = find.widgetWithText(
        FilledButton,
        'Finish Day and Continue',
      );
      expect(t.widget<FilledButton>(finish).onPressed, isNotNull);
      await t.tap(finish);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
        if (uiStore.snapshot.complete) break;
      }
      routine = uiStore.snapshot;
      expect(routine.complete, isTrue);
      expect(
        find.widgetWithText(FilledButton, 'Open full 40-question assessment'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );
}
