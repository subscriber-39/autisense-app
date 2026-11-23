import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/services/child_archive_service.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/widgets/child_archive_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'phase_five_test.dart' show host;

class _Archives implements ChildArchiveStore {
  _Archives(this.store);
  final FakeFirestoreService store;
  bool fail = false;
  int writes = 0;
  @override
  Future<void> setArchived(String p, String c, bool archived) async {
    writes++;
    if (fail) throw StateError('Offline');
    final child = store.children[c]!;
    store.children[c] = ChildProfile.fromMap({
      ...child.toMap(),
      'archived': archived,
    });
    store.changes.add(null);
  }
}

void main() {
  test('Legacy profile stays active and normal edits do not overwrite archive metadata', () {
    final original = testChild();
    expect(ChildProfile.fromMap(original.toMap()).archived, false);
    final archived = ChildProfile.fromMap({
      ...original.toMap(),
      'archived': true,
    });
    expect(archived.archived, true);
    expect(archived.ownedBy(parent.uid).archived, true);
    expect(archived.toMap().containsKey('archived'), false);
  });
  test('Archive/restore switches active child; preserves profiles and survives new state', () async {
    final store = FakeFirestoreService()
      ..children['child-a'] = testChild()
      ..children['sibling'] = ChildProfile.fromMap({
        ...testChild().toMap(),
        'id': 'sibling',
      });
    final archives = _Archives(store);
    AppState make() => AppState(
      authService: FakeAuthService(current: parent),
      store: store,
      archiveStore: archives,
    );
    final state = make()..start();
    await flush();
    state.selectChild('child-a');
    await state.archiveChild(testChild(), archived: true);
    await flush();
    expect(state.children.map((c) => c.id), ['sibling']);
    expect(state.archivedChildren.single.id, 'child-a');
    expect(state.selectedChild?.id, 'sibling');
    expect(store.children.length, 2);
    state.selectChild('child-a');
    expect(state.selectedChild?.id, 'sibling');
    state.dispose();
    final restored = make()..start();
    await flush();
    expect(restored.archivedChildren.single.id, 'child-a');
    await restored.archiveChild(
      restored.archivedChildren.single,
      archived: false,
    );
    await flush();
    expect(restored.children.length, 2);
    expect(restored.archivedChildren, isEmpty);
    restored.dispose();
  });
  test(
    'Failed archive and foreign profile never hide or delete local records',
    () async {
      final store = FakeFirestoreService()..children['child-a'] = testChild();
      final archives = _Archives(store)..fail = true;
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
        archiveStore: archives,
      )..start();
      await flush();
      await expectLater(
        state.archiveChild(testChild(), archived: true),
        throwsStateError,
      );
      expect(state.children.length, 1);
      final foreign = ChildProfile.fromMap({
        ...testChild().toMap(),
        'parentId': 'other',
      });
      await expectLater(
        state.archiveChild(foreign, archived: true),
        throwsStateError,
      );
      expect(archives.writes, 1);
      state.dispose();
    },
  );
  for (final mode in ['360', '390', '430', 'large', 'dark', 'rtl']) {
    testWidgets(
      'Archive honest reversible confirmation and restore layout $mode',
      (t) async {
        t.view.physicalSize = Size(double.tryParse(mode) ?? 360, 800);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = mode == 'large' ? 2 : 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final store = FakeFirestoreService()..children['child-a'] = testChild();
        final archives = _Archives(store);
        final state = AppState(
          authService: FakeAuthService(current: parent),
          store: store,
          archiveStore: archives,
        )..start();
        await flush();
        await t.pumpWidget(
          AppScope(
            state: state,
            child: host(
              Scaffold(body: ChildArchiveAction(child: testChild())),
              dark: mode == 'dark',
              locale: Locale(mode == 'rtl' ? 'ur' : 'en'),
            ),
          ),
        );
        await t.tap(find.text('Archive Child'));
        await t.pumpAndSettle();
        expect(find.textContaining('does not delete'), findsOneWidget);
        await t.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextButton),
          ),
        );
        await t.pumpAndSettle();
        expect(archives.writes, 0);
        await t.tap(find.text('Archive Child'));
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(FilledButton, 'Archive Child'));
        await t.pumpAndSettle();
        expect(state.archivedChildren.length, 1);
        expect(state.selectedChild, isNull);
        await t.pumpWidget(
          AppScope(
            state: state,
            child: host(
              const ArchivedChildrenScreen(),
              dark: mode == 'dark',
              locale: Locale(mode == 'rtl' ? 'ur' : 'en'),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Restore Child'));
        await t.pumpAndSettle();
        await t.tap(find.text('Restore Child'));
        await t.pumpAndSettle();
        await t.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        await t.pumpAndSettle();
        expect(state.children.length, 1);
        expect(state.archivedChildren, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        state.dispose();
      },
    );
  }
}
