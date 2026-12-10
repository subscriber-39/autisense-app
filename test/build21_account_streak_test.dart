import 'dart:io';

import 'package:autism_care_app/screens/settings/account_deletion_request.dart';
import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/services/app_open_streak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'phase_five_test.dart' show host;

class _Reauth extends FakeAuthService implements AccountReauthentication {
  _Reauth() : super(current: parent);
  final owners = <String>[];
  bool reject = true;

  @override
  Future<void> reauthenticate(String owner, String password) async {
    owners.add(owner);
    if (reject || owner != current?.uid) {
      throw StateError('Verification failed');
    }
  }
}

void main() {
  testWidgets(
    'Deletion request confirms, cancels and gates copy on reauthentication',
    (tester) async {
      final auth = _Reauth();
      final store = FakeFirestoreService()
        ..children['parent-a/child-a'] = testChild();
      final state = testState(auth: auth, store: store)..start();
      addTearDown(state.dispose);
      await flush();
      await tester.pumpWidget(
        AppScope(state: state, child: host(const AccountDeletionRequest())),
      );
      Future<void> open() async {
        await tester.tap(find.text('Delete Account'));
        await tester.pumpAndSettle();
        expect(
          find.text('Request permanent account deletion?'),
          findsOneWidget,
        );
      }

      await open();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(auth.owners, isEmpty);

      Future<void> verify() async {
        await open();
        await tester.enterText(find.byType(TextField), 'synthetic test input');
        await tester.tap(find.text('Verify and prepare request'));
        await tester.pumpAndSettle();
      }

      await verify();
      expect(find.text('Copy request'), findsNothing);
      auth.reject = false;
      await verify();
      expect(find.text('Copy request'), findsOneWidget);
      expect(auth.owners, [parent.uid, parent.uid]);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(state.user?.uid, parent.uid);
      expect(store.children, hasLength(1));
    },
  );

  test('Switching children displays only their own visit counts', () async {
    final dir = await Directory.systemTemp.createTemp(
      'autisense-child-visits-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final store = FakeFirestoreService()
      ..children['parent-a/a'] = testChild(id: 'a')
      ..children['parent-a/b'] = testChild(id: 'b');
    final state = AppState(
      authService: FakeAuthService(current: parent),
      store: store,
      streaks: AppOpenStreakStore(directory: () async => dir),
    )..start();
    addTearDown(state.dispose);
    await flush();
    state.selectChild('a');
    for (var day = 1; day <= 5; day++) {
      expect(await state.recordChildVisit(DateTime(2026, 12, day)), isTrue);
    }
    expect(state.childStreak, 5);
    state.selectChild('b');
    expect(state.childStreak, 0);
    expect(await state.recordChildVisit(DateTime(2026, 12, 5)), isTrue);
    expect(state.childStreak, 1);
    state.selectChild('a');
    expect(state.childStreak, 5);
  });
}
