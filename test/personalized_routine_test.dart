import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/app_open_streak.dart';

import 'personalized_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late PersonalizedRoutineStore store;
  late List<Map<String, dynamic>> catalog;
  final start = DateTime(2026, 11, 1);
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('build12-routine-');
    store = PersonalizedRoutineStore(directory: () async => dir);
    catalog = await ClientActivityCatalog.load();
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  for (final topics in [1, 16, 31]) {
    for (final finalStatus in [
      'Participated',
      'Skipped',
      'Declined',
      'Stopped early',
    ]) {
      test(
        'Build13 $topics topics: Offered cannot finish; $finalStatus persists without duplicate counts',
        () async {
          final flags = ScreeningQuestions.all
              .where((q) => !ActivityTopicMatching.referralOnly.contains(q.id))
              .take(topics)
              .map((q) => q.id)
              .toSet();
          var r = await store.start(
            'p/a',
            personalizedFixture(flags: flags),
            catalog,
            start,
          );
          final ids = r.activities(1);
          expect(
            ids.length,
            topics == 1
                ? 1
                : topics == 16
                ? 2
                : 3,
          );
          final late = DateTime(2026, 11, 3, 14);
          await store.record(
            'p/a',
            r.id,
            1,
            ids.first,
            status: 'Offered',
            comfort: 'Uncertain',
            notes: '',
            now: late,
          );
          await expectLater(
            store.finish('p/a', r.id, 1, late),
            throwsStateError,
          );
          for (final id in ids) {
            r = await store.record(
              'p/a',
              r.id,
              1,
              id,
              status: finalStatus,
              comfort: 'Uncertain',
              notes: '',
              now: late,
            );
          }
          expect(r.canFinish(1, late), true);
          final counts = r.completedActivities;
          final finished = await Future.wait([
            store.finish('p/a', r.id, 1, late),
            store.finish('p/a', r.id, 1, late),
          ]);
          expect(finished.last.finished.length, 1);
          final restored = (await PersonalizedRoutineStore(
            directory: () async => dir,
          ).load('p/a')).single;
          expect(restored.completedActivities, counts);
          expect(
            restored.finished['1']['status'],
            finalStatus == 'Participated' ? 'completed' : 'with_skips',
          );
          expect(
            restored.record(1, ids.first)!['recordedAt'],
            late.toUtc().toIso8601String(),
          );
          expect(restored.currentDay, 2);
          expect(restored.available(2, late), true);
          expect(restored.available(4, late), false);
          expect(await store.load('p/b'), isEmpty);
          expect(restored.snapshot, r.snapshot);
        },
      );
    }
  }
  test('Latest eligible full completed screening; no foreign, old or partial baseline', () {
    final older = personalizedFixture(
      id: 'old',
      completed: DateTime.utc(2026, 1, 1),
    );
    final latest = personalizedFixture(id: 'latest');
    final foreign = personalizedFixture(
      parent: 'other',
      id: 'foreign',
      completed: DateTime.utc(2026, 2),
    );
    final incomplete = ScreeningSession(
      sessionId: 'partial',
      parentId: 'p',
      childId: 'a',
      startedAt: start,
      answers: latest.answers.take(39).toList(),
      isComplete: true,
      completedAt: start,
    );
    expect(
      ActivityTopicMatching.baseline([
        foreign,
        older,
        incomplete,
        latest,
      ], 'p/a')!.sessionId,
      'latest',
    );
    expect(
      ActivityTopicMatching.baseline([foreign, incomplete], 'p/a'),
      isNull,
    );
  });
  for (final q in ScreeningQuestions.all) {
    test('Exact concern-response mapping ${q.id}', () async {
      final normal = personalizedFixture(flags: {q.id});
      final expectedReverse = {
        'social_09',
        'speech_04',
        'speech_07',
        'speech_10',
        'cognitive_04',
        'cognitive_05',
        'cognitive_10',
        'motor_01',
        'motor_03',
        'motor_05',
        'motor_07',
        'motor_09',
      };
      expect(
        normal.answers[q.number - 1].response,
        expectedReverse.contains(q.id),
      );
      if (ActivityTopicMatching.referralOnly.contains(q.id)) {
        await expectLater(
          store.start('p/a', normal, catalog, start),
          throwsStateError,
        );
      } else {
        final r = await store.start('p/a', normal, catalog, start);
        expect(r.snapshot['activityIds'], [
          '${q.domain.name}-q${(q.number - 1) % 10 + 1}',
        ]);
        expect(r.snapshot['days'].length, 15);
      }
    });
  }
  test('Different child topics produce deterministic different schedules and all topics covered', () async {
    final a = await store.start('p/a', personalizedFixture(), catalog, start);
    final b = await store.start(
      'p/b',
      personalizedFixture(
        child: 'b',
        flags: {'speech_05', 'motor_06', 'social_02'},
      ),
      catalog,
      start,
    );
    expect(a.activities(1), ['social-q2']);
    expect(b.activities(1), ['social-q2']);
    expect(b.activities(2), ['speech-q5']);
    expect(b.activities(3), ['motor-q6']);
    for (var d = 1; d < 15; d++) {
      expect(
        b.activities(d).toSet().intersection(b.activities(d + 1).toSet()),
        isEmpty,
      );
    }
    expect(a.snapshot['days'], isNot(equals(b.snapshot['days'])));
    final restored = (await PersonalizedRoutineStore(
      directory: () async => dir,
    ).load('p/b')).single;
    expect(restored.snapshot, b.snapshot);
    expect(await store.load('other/b'), isEmpty);
  });
  test('All 38 supportive topics covered in 15 days; no observation-only exercises', () async {
    final r = await store.start(
      'p/a',
      personalizedFixture(
        flags: ScreeningQuestions.all.map((q) => q.id).toSet(),
      ),
      catalog,
      start,
    );
    final ids = [for (var d = 1; d <= 15; d++) ...r.activities(d)];
    expect(ids.toSet().length, 38);
    expect(
      ids,
      containsAll(
        catalog
            .where((a) => !['motor-q5', 'speech-q10'].contains(a['id']))
            .map((a) => a['id']),
      ),
    );
    expect(r.snapshot['observationQuestionIds'], ['speech_10', 'motor_05']);
  });
  test(
    'No flags and referral-only topics do not fabricate a schedule',
    () async {
      await expectLater(
        store.start('p/a', personalizedFixture(flags: {}), catalog, start),
        throwsStateError,
      );
      await expectLater(
        store.start(
          'p/a',
          personalizedFixture(flags: {'speech_10', 'motor_05'}),
          catalog,
          start,
        ),
        throwsStateError,
      );
      expect(await store.load('p/a'), isEmpty);
    },
  );
  test('Active snapshot immutable and duplicate starts preserve baseline despite newer screening', () async {
    final original = personalizedFixture();
    final before = jsonEncode(
      original.toMap(),
      toEncodable: (v) => v.toString(),
    );
    final all = await Future.wait([
      store.start('p/a', original, catalog, start),
      store.start(
        'p/a',
        personalizedFixture(id: 'new', flags: {'motor_02'}),
        catalog,
        start,
      ),
    ]);
    expect(all[0].id, all[1].id);
    expect((await store.load('p/a')).length, 1);
    expect(all[1].snapshot['baselineSessionId'], 'baseline');
    expect(
      () => all.first.snapshot['baseline'][0]['response'] = true,
      throwsUnsupportedError,
    );
    expect(
      () => all.first.snapshot['days'][0]['activities'].add('motor-q2'),
      throwsUnsupportedError,
    );
    expect(
      jsonEncode(original.toMap(), toEncodable: (v) => v.toString()),
      before,
    );
  });
  test('Video opening is not completion; explicit participation deduplicates timestamps', () async {
    final r = await store.start('p/a', personalizedFixture(), catalog, start);
    await expectLater(store.finish('p/a', r.id, 1, start), throwsStateError);
    final a = await store.record(
      'p/a',
      r.id,
      1,
      'social-q2',
      status: 'Participated',
      comfort: 'Comfortable',
      notes: 'optional',
      now: start,
    );
    final b = await store.record(
      'p/a',
      r.id,
      1,
      'social-q2',
      status: 'Participated',
      comfort: 'Comfortable',
      notes: 'updated',
      now: start.add(const Duration(hours: 1)),
    );
    expect(b.completedActivities, 1);
    expect(
      a.record(1, 'social-q2')!['completedAt'],
      b.record(1, 'social-q2')!['completedAt'],
    );
    final finished = await store.finish('p/a', r.id, 1, start);
    expect(finished.finished['1']['status'], 'completed');
    final retry = await store.finish('p/a', r.id, 1, start);
    expect(retry.finished, finished.finished);
    expect(retry.completedActivities, 1);
  });
  test(
    'Declines and skips are amber, not green or completed activity counts',
    () async {
      final r = await store.start('p/a', personalizedFixture(), catalog, start);
      await store.record(
        'p/a',
        r.id,
        1,
        'social-q2',
        status: 'Declined',
        comfort: 'Uncertain',
        notes: 'rest',
        now: start,
      );
      final next = await store.finish('p/a', r.id, 1, start);
      expect(next.finished['1']['status'], 'with_skips');
      expect(next.completedActivities, 0);
      await expectLater(
        store.record(
          'p/a',
          r.id,
          1,
          'social-q2',
          status: 'Participated',
          comfort: 'Comfortable',
          notes: '',
          now: start,
        ),
        throwsStateError,
      );
    },
  );
  test('Calendar days and preceding-day closure gate recording; cannot finish partially recorded day', () async {
    final r = await store.start(
      'p/a',
      personalizedFixture(
        flags: ScreeningQuestions.all.map((q) => q.id).toSet(),
      ),
      catalog,
      start,
    );
    await expectLater(
      store.record(
        'p/a',
        r.id,
        2,
        r.activities(2).first,
        status: 'Participated',
        comfort: 'Comfortable',
        notes: '',
        now: start,
      ),
      throwsStateError,
    );
    await store.record(
      'p/a',
      r.id,
      1,
      r.activities(1).first,
      status: 'Participated',
      comfort: 'Comfortable',
      notes: '',
      now: start,
    );
    await expectLater(store.finish('p/a', r.id, 1, start), throwsStateError);
  });
  test('All 15 days, separate exact-subset follow-up, immutable baseline and referral comparison', () async {
    var r = await store.start(
      'p/a',
      personalizedFixture(flags: {'social_02', 'speech_05'}),
      catalog,
      start,
    );
    final snap = jsonEncode(r.snapshot);
    await expectLater(
      store.followUp('p/a', r.id, {'social_02': true}, '', start),
      throwsStateError,
    );
    for (var d = 1; d <= 15; d++) {
      final date = DateTime(start.year, start.month, start.day + d - 1);
      for (final id in r.activities(d)) {
        r = await store.record(
          'p/a',
          r.id,
          d,
          id,
          status: d == 2 ? 'Skipped' : 'Participated',
          comfort: 'Comfortable',
          notes: '',
          now: date,
        );
      }
      r = await store.finish('p/a', r.id, d, date);
    }
    expect(r.complete, true);
    expect(r.completedActivities, 14);
    expect(r.questions.map((q) => q['id']), ['social_02', 'speech_05']);
    await expectLater(
      store.followUp(
        'p/a',
        r.id,
        {'social_02': true},
        '',
        DateTime(2026, 11, 15),
      ),
      throwsStateError,
    );
    r = await store.followUp(
      'p/a',
      r.id,
      {'social_02': true, 'speech_05': false},
      'Parent observation',
      DateTime(2026, 11, 15),
    );
    expect(r.hasRemainingConcerns, true);
    expect(jsonEncode(r.snapshot), snap);
    expect(r.followUp!['answers'].length, 2);
    final repeated = await store.followUp(
      'p/a',
      r.id,
      {'social_02': false, 'speech_05': true},
      'overwrite',
      DateTime(2026, 11, 16),
    );
    expect(repeated.followUp, r.followUp);
    expect(r.followUp!.keys, isNot(contains('domains')));
    expect(r.followUp!.keys, isNot(contains('confidence')));
  });
  test('Civil day schedule spans daylight-saving transitions without changing assignments', () async {
    zones.initializeTimeZones();
    final zone = tz.getLocation('America/Chicago');
    final now = tz.TZDateTime(zone, 2026, 3, 7, 23);
    final r = await store.start('p/a', personalizedFixture(), catalog, now);
    expect(r.date(1), '2026-03-07');
    expect(r.date(15), '2026-03-21');
  });
  test('Streak first/repeated/consecutive/missed/backward dates and UTC high-water safe', () {
    var s = AppOpenStreakStore.advance({}, DateTime.utc(2026, 1, 1));
    expect(s['count'], 1);
    s = AppOpenStreakStore.advance(s, DateTime.utc(2026, 1, 1, 23));
    expect(s['count'], 1);
    s = AppOpenStreakStore.advance(s, DateTime.utc(2026, 1, 2));
    expect(s['count'], 2);
    s = AppOpenStreakStore.advance(s, DateTime.utc(2026, 1, 4));
    expect(s['count'], 1);
    final before = Map.from(s);
    s = AppOpenStreakStore.advance(s, DateTime.utc(2026, 1, 3));
    expect(s, before);
  });
  test('Streak timezone changes do not duplicate a repeated local date or use DST hours', () {
    zones.initializeTimeZones();
    final chicago = tz.getLocation('America/Chicago'),
        newYork = tz.getLocation('America/New_York');
    var s = AppOpenStreakStore.advance(
      {},
      tz.TZDateTime(chicago, 2026, 3, 7, 23),
    );
    s = AppOpenStreakStore.advance(s, tz.TZDateTime(newYork, 2026, 3, 8, 2));
    expect(s['count'], 2);
    s = AppOpenStreakStore.advance(s, tz.TZDateTime(chicago, 2026, 3, 8, 3));
    expect(s['count'], 2);
    s = AppOpenStreakStore.advance(s, tz.TZDateTime(chicago, 2026, 3, 9, 1));
    expect(s['count'], 3);
  });
  test(
    'Child visits survive restart, isolate children and parents, and expire',
    () async {
      final s = AppOpenStreakStore(directory: () async => dir);
      for (var day = 1; day <= 5; day++) {
        final date = DateTime(2026, 11, day);
        expect(await s.record('parent-a', 'a', date), day);
        expect(await s.record('parent-a', 'a', date), day);
      }
      final restored = AppOpenStreakStore(directory: () async => dir);
      final today = DateTime(2026, 11, 5);
      expect(await restored.read('parent-a', 'a', today), 5);
      expect(await restored.read('parent-a', 'b', today), 0);
      expect(await restored.record('parent-a', 'b', today), 1);
      expect(await restored.read('parent-b', 'a', today), 0);
      final afterGap = DateTime(2026, 11, 7);
      expect(await restored.read('parent-a', 'a', afterGap), 0);
      expect(await restored.record('parent-a', 'a', afterGap), 1);
    },
  );
}
