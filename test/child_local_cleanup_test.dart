import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';

import 'personalized_fixture.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/services/child_local_cleanup.dart';
import 'package:autism_care_app/services/local_child_photos.dart';
import 'package:autism_care_app/support/services/parent_activity_planner.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Confirmed deletion cleans only child-local plan and activity scopes; journal survives until completion', () async {
    final dir = await Directory.systemTemp.createTemp('child-cleanup-qa');
    try {
      final cleanup = ChildLocalCleanup(directory: () async => dir);
      final planner = ParentActivityPlanner(directory: () async => dir);
      final photo = LocalChildPhotos(
        currentOwner: () => 'p',
        directory: () async => dir,
      );
      final plan = ParentActivityPlan(
        id: 'cycle',
        choices: {
          1: ['motor-q2'],
        },
      );
      final personalized = PersonalizedRoutineStore(
        directory: () => Future.value(dir),
      );
      await personalized.start(
        'p/a',
        personalizedFixture(),
        await ClientActivityCatalog.load(),
        DateTime(2026, 5, 1),
      );
      await planner.save('p/a', plan);
      await planner.save('p/b', ParentActivityPlan(id: 'other'));
      File activity(String owner) => File(
        '${dir.path}/activity-${sha256.convert(utf8.encode('$owner/motor-q2'))}.json',
      );
      final original = activity('p/a'),
          scoped = activity(planner.activityOwner('p/a', plan, 1)),
          other = activity('p/b');
      for (final f in [original, scoped, other]) {
        await f.writeAsString('{}');
      }
      await cleanup.remember('p', 'a');
      expect(await cleanup.pending('p'), ['a']);
      expect(await cleanup.pending('other'), isEmpty);
      await expectLater(
        cleanup.clear('p', 'a', photo, () => false),
        throwsStateError,
      );
      expect(await original.exists(), true);
      expect(await cleanup.pending('p'), ['a']);
      await cleanup.clear('p', 'a', photo, () => true);
      expect(await original.exists(), false);
      expect(await scoped.exists(), false);
      expect(await other.exists(), true);
      expect(await planner.load('p/a'), isEmpty);
      expect(await personalized.load('p/a'), isEmpty);
      await expectLater(
        personalized.start(
          'p/a',
          personalizedFixture(),
          await ClientActivityCatalog.load(),
          DateTime(2026, 5, 1),
        ),
        throwsStateError,
      );
      expect((await planner.load('p/b')).single.id, 'other');
      expect(await cleanup.pending('p'), isEmpty);
      photo.dispose();
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
