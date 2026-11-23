import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/screens/home/home_screen.dart';

import 'fakes.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/support/services/parent_activity_planner.dart';
import 'package:autism_care_app/widgets/delete_child_action.dart';
import 'package:autism_care_app/services/child_deletion_service.dart';

import 'phase_five_test.dart' show host;

void main() {
  late Directory dir;
  late ParentActivityPlanner store;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('parent-planner-test-');
    store = ParentActivityPlanner(directory: () async => dir);
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  test(
    'Planner starts empty and persists parent choices after service restart',
    () async {
      expect(await store.load('parent/child'), isEmpty);
      final p = ParentActivityPlan(
        id: 'test',
        choices: {
          1: ['motor-q2'],
          15: ['speech-q9'],
        },
      );
      await store.save('parent/child', p);
      final restored = (await ParentActivityPlanner(
        directory: () async => dir,
      ).load('parent/child')).single;
      expect(restored.choices[1], ['motor-q2']);
      expect(restored.choices[15], ['speech-q9']);
    },
  );
  test(
    'All 15 days save and completion never requires participation',
    () async {
      final p = ParentActivityPlan(id: 'test');
      for (var d = 1; d <= 15; d++) {
        p.day = d;
        p.finished.add(d);
        await store.save('p/c', p);
      }
      p.complete = true;
      await store.save('p/c', p);
      final restored = (await store.load('p/c')).single;
      expect(restored.day, 15);
      expect(restored.finished.length, 15);
      expect(restored.complete, true);
      expect(restored.choices, isEmpty);
    },
  );
  test('Child and parent storage isolation with same child ID', () async {
    await store.save('p/a', ParentActivityPlan(id: 'a'));
    expect(await store.load('p/b'), isEmpty);
    expect(await store.load('other/a'), isEmpty);
  });
  test(
    'Completed cycles stay readable and new cycle does not erase history',
    () async {
      await store.save('p/c', ParentActivityPlan(id: 'old', complete: true));
      await store.save('p/c', ParentActivityPlan(id: 'new'));
      expect((await store.load('p/c')).map((p) => p.id), ['old', 'new']);
    },
  );
  test(
    'Corrupt persisted routine fails visibly instead of replacing history',
    () async {
      final f = await store.file('p/c');
      await f.writeAsString('broken');
      await expectLater(store.load('p/c'), throwsFormatException);
      await expectLater(
        store.save('p/c', ParentActivityPlan(id: 'new')),
        throwsFormatException,
      );
      expect(await f.readAsString(), 'broken');
    },
  );
  test('Production/client-review deletion defaults disabled', () {
    expect(childDeletionEnabled, false);
  });
  testWidgets(
    'Delete cancel and explicit checkbox protect against one-tap deletion',
    (t) async {
      var calls = 0;
      await t.pumpWidget(
        host(
          DeleteChildAction(
            name: 'Long child name',
            onDelete: () async {
              calls++;
            },
          ),
        ),
      );
      await t.tap(find.byType(IconButton));
      await t.pumpAndSettle();
      expect(find.text('Delete Child Profile?'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Delete Child'),
            )
            .onPressed,
        isNull,
      );
      await t.tap(
        find.widgetWithText(TextButton, 'Cancel').evaluate().isNotEmpty
            ? find.widgetWithText(TextButton, 'Cancel')
            : find.byType(TextButton).first,
      );
      await t.pumpAndSettle();
      expect(calls, 0);
      await t.tap(find.byType(IconButton));
      await t.pumpAndSettle();
      await t.tap(find.byType(Checkbox));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete Child'));
      await t.pumpAndSettle();
      expect(calls, 1);
    },
  );
  testWidgets('Backend failure never reports deletion success', (t) async {
    await t.pumpWidget(
      host(
        DeleteChildAction(
          name: 'Child',
          onDelete: () async => throw StateError('partial'),
        ),
      ),
    );
    await t.tap(find.byType(IconButton));
    await t.pumpAndSettle();
    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete Child'));
    await t.pumpAndSettle();
    expect(find.textContaining('Deletion is not confirmed'), findsOneWidget);
  });
  for (final mode in ['360', 'dark', 'rtl', 'large']) {
    testWidgets('Delete confirmation responsive $mode', (t) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = mode == 'large' ? 2 : 1;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        host(
          MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(mode == 'large' ? 2 : 1),
            ),
            child: DeleteChildAction(
              name: 'A very long child profile name that wraps safely',
              onDelete: () async {},
            ),
          ),
          dark: mode == 'dark',
          locale: Locale(mode == 'rtl' ? 'ur' : 'en'),
        ),
      );
      await t.tap(find.byType(IconButton));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(
        find.widgetWithText(TextButton, 'Cancel').evaluate().isNotEmpty
            ? find.widgetWithText(TextButton, 'Cancel')
            : find.byType(TextButton).first,
      );
      await t.pumpAndSettle();
    });
  }
  testWidgets(
    'Last-child server snapshot shows existing add-child empty state',
    (t) async {
      final repository = FakeFirestoreService()
        ..children['child-a'] = testChild();
      final app = await signedInState(store: repository);
      repository.children.clear();
      repository.changes.add(null);
      await flush();
      await t.pumpWidget(
        AppScope(
          state: app,
          child: host(HomeScreen(onNavigate: (_) {})),
        ),
      );
      await t.pumpAndSettle();
      expect(app.selectedChild, isNull);
      expect(find.text('Register Your Child'), findsOneWidget);
      expect(find.byTooltip('Edit Child'), findsNothing);
      await t.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}
