import 'dart:io';

import 'package:autism_care_app/support/screens/personalized_routine_screen.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/routine_time_authority.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/personalized_fixture.dart';
import '../test/phase_five_test.dart' show host;

class _InterruptedLegacyAuthority implements RoutineTimeAuthority {
  _InterruptedLegacyAuthority(this.now, this.savedAnchor);
  DateTime now;
  final RoutineTimeAnchor savedAnchor;
  final receipts = <int, DateTime>{};

  @override
  Future<RoutineTimeAnchor> anchor(
    String owner,
    String key,
    int firstDay, {
    ({String cycleId, String baselineSessionId})? binding,
  }) async => savedAnchor;

  @override
  Future<DateTime> finalize(
    String owner,
    String key,
    int day,
    DateTime civilOpening,
  ) async {
    if (now.isBefore(civilOpening)) {
      throw RoutineIneligibleFailure(day, routineDate(civilOpening));
    }
    if (day > savedAnchor.firstDay && !receipts.containsKey(day - 1)) {
      throw RoutineIneligibleFailure(
        day,
        routineDate(civilOpening),
        previousDay: day - 1,
      );
    }
    return receipts.putIfAbsent(day, () => now);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Interrupted legacy Day 3 repairs, advances and all 15 days persist',
    (tester) async {
      final directory = await Directory.systemTemp.createTemp(
        'autisense-build18-',
      );
      addTearDown(() => directory.delete(recursive: true));
      const owner = 'parent-a/child-a';
      final catalog = await ClientActivityCatalog.load();
      final legacy = PersonalizedRoutineStore(directory: () async => directory);
      var routine = await legacy.start(
        owner,
        personalizedFixture(
          parent: 'parent-a',
          child: 'child-a',
          flags: {'motor_02'},
        ),
        catalog,
        DateTime.utc(2026, 11, 1),
      );
      for (var day = 1; day <= 2; day++) {
        final date = DateTime.utc(2026, 11, day);
        await legacy.record(
          owner,
          routine.id,
          day,
          routine.activities(day).single,
          status: 'Participated',
          comfort: 'Comfortable',
          notes: 'Preserved Day $day',
          now: date,
        );
        routine = await legacy.finish(owner, routine.id, day, date);
      }
      final originalDayOne = Map<String, dynamic>.from(routine.finished['1']);
      final originalDayTwo = Map<String, dynamic>.from(routine.finished['2']);
      final authority = _InterruptedLegacyAuthority(
        DateTime.utc(2026, 11, 3, 12),
        RoutineTimeAnchor(DateTime.utc(2026, 11, 1, 12), 1, 0, 'UTC'),
      );
      final store = PersonalizedRoutineStore(
        directory: () async => directory,
        timeAuthority: authority,
      );
      await store.record(
        owner,
        routine.id,
        3,
        routine.activities(3).single,
        status: 'Participated',
        comfort: 'Comfortable',
        notes: 'Day 3 response survives',
        now: authority.now,
      );
      routine = (await store.load(owner)).single;

      await tester.pumpWidget(
        host(
          PersonalizedRoutineScreen(
            owner: owner,
            routine: routine,
            store: store,
            clock: () => authority.now,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Day 3 of 15'), findsOneWidget);
      final finish = find.text('Finish Day and Continue');
      await tester.ensureVisible(finish);
      await tester.tap(finish);
      await tester.pumpAndSettle();
      expect(find.text('Day 4 of 15'), findsOneWidget);
      expect(authority.receipts.keys, [1, 2, 3]);

      routine = (await store.load(owner)).single;
      expect(routine.finished['1'], originalDayOne);
      expect(routine.finished['2'], originalDayTwo);
      expect(routine.finished['3']['status'], 'completed');
      expect(
        routine.record(3, routine.activities(3).single)?['notes'],
        'Day 3 response survives',
      );

      for (var day = 4; day <= 15; day++) {
        authority.now = DateTime.utc(2026, 11, day, 12);
        await store.record(
          owner,
          routine.id,
          day,
          routine.activities(day).single,
          status: day == 5 ? 'Skipped' : 'Participated',
          comfort: 'Comfortable',
          notes: '',
          now: authority.now,
        );
        routine = await store.finish(owner, routine.id, day, authority.now);
      }
      expect(routine.complete, isTrue);
      expect(routine.finished['5']['status'], 'with_skips');
      expect(routine.assessmentEligible(authority.now), isTrue);
      expect(authority.receipts, hasLength(15));

      final restarted = PersonalizedRoutineStore(
        directory: () async => directory,
        timeAuthority: authority,
      );
      final restored = (await restarted.load(owner)).single;
      expect(restored.toMap(), routine.toMap());
      expect(
        (await restarted.finish(owner, routine.id, 15, authority.now)).toMap(),
        routine.toMap(),
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
