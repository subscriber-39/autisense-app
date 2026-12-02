import 'dart:io';

import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/routine_time_authority.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'personalized_fixture.dart';

class _Server implements RoutineTimeAuthority {
  _Server(this.now);
  DateTime now;
  bool offline = false;
  final anchors = <(String, String), RoutineTimeAnchor>{};
  final receipts = <(String, String, int), DateTime>{};

  @override
  Future<RoutineTimeAnchor> anchor(
    String owner,
    String key,
    int firstDay, {
    ({String cycleId, String baselineSessionId})? binding,
  }) async {
    if (offline) throw RoutineConnectionFailure();
    return anchors.putIfAbsent((
      owner,
      key,
    ), () => RoutineTimeAnchor(now, firstDay, 0, 'UTC'));
  }

  @override
  Future<DateTime> finalize(
    String owner,
    String key,
    int day,
    DateTime opening,
  ) async {
    if (offline) throw RoutineConnectionFailure();
    final a = anchors[(owner, key)]!;
    final fixed = a.startCivilDate.add(Duration(days: day - a.firstDay));
    if (now.isBefore(opening) || now.isBefore(fixed)) {
      throw RoutineIneligibleFailure(day, routineDate(opening));
    }
    if (day > a.firstDay && !receipts.containsKey((owner, key, day - 1))) {
      throw RoutineIneligibleFailure(
        day,
        routineDate(opening),
        previousDay: day - 1,
      );
    }
    return receipts.putIfAbsent((owner, key, day), () => now);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final first = DateTime.utc(2026, 11, 8, 10);
  late Directory dir;
  late _Server server;
  late PersonalizedRoutineStore store;
  const owner = 'p/a';
  final baseline = personalizedFixture(flags: {'motor_02'});
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('routine-trust-');
    server = _Server(first);
    store = PersonalizedRoutineStore(
      directory: () async => dir,
      timeAuthority: server,
    );
  });
  tearDown(() async => dir.delete(recursive: true));

  Future<void> record(
    PersonalizedRoutineStore target,
    PersonalizedRoutine cycle,
    int day,
    DateTime device,
    String status,
  ) => target.record(
    owner,
    cycle.id,
    day,
    cycle.activities(day).single,
    status: status,
    comfort: 'Comfortable',
    notes: 'Local only',
    now: device,
  );

  test('A spoofed date cannot finalize future days; drafts survive offline and retry across restart', () async {
    final future = first.add(const Duration(days: 40));
    final cycle = await store.start(
      owner,
      baseline,
      await ClientActivityCatalog.load(),
      future,
    );
    expect(cycle.date(1), '2026-11-08');
    expect(cycle.verifiedKey, startsWith('v_'));
    await record(store, cycle, 1, future, 'Offered');
    await expectLater(
      store.finish(owner, cycle.id, 1, future),
      throwsStateError,
    );
    server.offline = true;
    await record(store, cycle, 1, future, 'Participated');
    await expectLater(
      store.finish(owner, cycle.id, 1, future),
      throwsStateError,
    );
    store = PersonalizedRoutineStore(
      directory: () async => dir,
      timeAuthority: server,
    );
    final saved = (await store.load(owner)).single;
    expect(saved.record(1, cycle.activities(1).single)?['notes'], 'Local only');
    expect(saved.finished, isEmpty);
    server.offline = false;
    await store.finish(owner, cycle.id, 1, DateTime.utc(2000));
    await record(store, cycle, 2, future, 'Skipped');
    await expectLater(
      store.finish(owner, cycle.id, 2, future),
      throwsStateError,
    );
    server.now = first.add(const Duration(days: 15));
    for (var day = 2; day <= 15; day++) {
      await record(store, cycle, day, future, 'Skipped');
      await store.finish(owner, cycle.id, day, DateTime.utc(2000));
    }
    final completed = await store.finish(owner, cycle.id, 15, future);
    expect(completed.assessmentEligible(DateTime.utc(2000)), isTrue);
    expect(completed.finished['1']['status'], 'completed');
    expect(completed.finished['2']['status'], 'with_skips');
    expect(completed.completedActivities, 1);
    expect(server.receipts.length, 15);
    expect(await store.load('p/b'), isEmpty);
  });

  test(
    'Partial legacy cycles retain receipts and anchor only the remaining days',
    () async {
      final legacy = PersonalizedRoutineStore(directory: () async => dir);
      final cycle = await legacy.start(
        owner,
        baseline,
        await ClientActivityCatalog.load(),
        first,
      );
      await record(legacy, cycle, 1, first, 'Participated');
      await legacy.finish(owner, cycle.id, 1, first);
      final old = (await legacy.load(owner)).single;
      server.now = first.add(const Duration(days: 2));
      await record(store, old, 2, server.now, 'Skipped');
      final migrated = await store.finish(owner, cycle.id, 2, server.now);
      expect(migrated.finished['1'], old.finished['1']);
      expect(migrated.assessmentSessionId, old.assessmentSessionId);
      expect(migrated.dayServerVerified(1), isFalse);
      expect(migrated.dayServerVerified(2), isTrue);
      expect(server.anchors.values.single.firstDay, 2);
      expect(migrated.assessmentEligible(server.now), isFalse);
    },
  );

  test('Day 3 repairs an interrupted legacy predecessor chain without losing local progress', () async {
    final legacy = PersonalizedRoutineStore(directory: () async => dir);
    var cycle = await legacy.start(
      owner,
      baseline,
      await ClientActivityCatalog.load(),
      first,
    );
    for (var day = 1; day <= 2; day++) {
      final date = first.add(Duration(days: day - 1));
      await record(legacy, cycle, day, date, 'Participated');
      cycle = await legacy.finish(owner, cycle.id, day, date);
    }
    final dayOne = Map<String, dynamic>.from(cycle.finished['1']);
    final dayTwo = Map<String, dynamic>.from(cycle.finished['2']);

    // Reproduces the reported migration state: the server anchor survived,
    // but its immutable Day 1/2 receipts did not.
    server.now = first.add(const Duration(days: 2));
    server.anchors[(owner, cycle.timingKey)] = RoutineTimeAnchor(
      first,
      1,
      0,
      'UTC',
    );
    await record(store, cycle, 3, server.now, 'Skipped');
    final repaired = await store.finish(owner, cycle.id, 3, DateTime.utc(2000));

    expect(repaired.finished['1'], dayOne);
    expect(repaired.finished['2'], dayTwo);
    expect(repaired.finished['3']['status'], 'with_skips');
    expect(repaired.currentDay, 4);
    expect(server.receipts.keys.map((value) => value.$3), [1, 2, 3]);
    final retry = await store.finish(owner, cycle.id, 3, DateTime.utc(2000));
    expect(retry.toMap(), repaired.toMap());
    expect(server.receipts, hasLength(3));
    final restarted = PersonalizedRoutineStore(
      directory: () async => dir,
      timeAuthority: server,
    );
    expect((await restarted.load(owner)).single.toMap(), repaired.toMap());
  });

  test('Server-source metadata rejects cache or pending server timestamp estimates', () {
    final value = Timestamp.fromDate(first);
    for (final (fromCache, pending) in [
      (true, false),
      (false, true),
      (true, true),
    ]) {
      expect(
        () => FirestoreRoutineTimeAuthority.confirmedTimestamp(
          value,
          fromCache: fromCache,
          hasPendingWrites: pending,
        ),
        throwsStateError,
      );
    }
    expect(
      FirestoreRoutineTimeAuthority.confirmedTimestamp(
        value,
        fromCache: false,
        hasPendingWrites: false,
      ),
      first,
    );
  });
}
