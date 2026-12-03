import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/state/app_state.dart';

import 'fakes.dart';

void main() {
  test('Age boundaries include 24 through 72 completed months only', () {
    final now = DateTime(2026, 9, 8);
    expect(ChildProfile.isEligible(DateTime(2024, 9, 8), now), isTrue);
    expect(ChildProfile.isEligible(DateTime(2024, 9, 9), now), isFalse);
    expect(ChildProfile.isEligible(DateTime(2020, 9, 9), now), isTrue);
    expect(ChildProfile.isEligible(DateTime(2020, 9, 8), now), isTrue);
    expect(ChildProfile.isEligible(DateTime(2020, 8, 8), now), isFalse);
    expect(ChildProfile.isEligible(DateTime(2019, 9, 8), now), isFalse);
    expect(
      ChildProfile.ageLabel(DateTime(2023, 10, 9), now),
      'Age: 2 years 10 months',
    );
  });
  test('Child model round trips Firestore dates and demographics', () {
    final child = testChild();
    final map = child.toMap(now: DateTime(2026, 9, 8));
    final restored = ChildProfile.fromMap(map);
    expect(restored.id, child.id);
    expect(restored.parentId, 'parent-a');
    expect(restored.dateOfBirth, child.dateOfBirth);
    expect(restored.familyHistory, child.familyHistory);
    expect(restored.primaryLanguage, ChildLanguage.urdu);
    expect(restored.createdAt, child.createdAt);
    expect(map['ageYears'], 3);
    expect(map['ageMonths'], 8);
  });
  test('Multiple profiles persist and selected profile changes; logout only clears memory', () async {
    final store = FakeFirestoreService();
    final state = await signedInState(store: store);
    for (final id in ['a', 'b']) {
      await state.addChild(testChild(id: id));
    }
    await flush();
    expect(state.selectedChild?.id, 'b');
    state.selectChild('a');
    expect(state.selectedChild?.id, 'a');
    expect(() => state.children.clear(), throwsUnsupportedError);
    await state.logout();
    expect(state.children, isEmpty);
    expect(state.sessions, isEmpty);
    expect(store.children.length, 2);
    state.dispose();
  });
  test(
    'Registration writes parent details and retries partial parent failure',
    () async {
      final store = FakeFirestoreService()
        ..parentFailure = StateError('offline');
      final state = testState(store: store);
      state.start();
      await flush();
      await state.authenticate(
        register: true,
        email: 'aisha@example.com',
        password: 'password123',
        name: 'Aisha',
        phone: '123',
      );
      expect(state.loggedIn, isTrue);
      expect(state.parentError, isNotNull);
      store.parentFailure = null;
      await state.retryParent();
      expect(store.parents['parent-a']?.name, 'Aisha');
      expect(store.parents['parent-a']?.phone, '123');
      expect(state.parentError, isNull);
      state.dispose();
    },
  );
  test('Failed child writes do not report success', () async {
    final store = FakeFirestoreService()..childFailure = StateError('denied');
    final state = await signedInState(store: store);
    await expectLater(state.addChild(testChild()), throwsStateError);
    expect(state.children, isEmpty);
    store.childFailure = null;
    await state.addChild(testChild());
    expect(state.children.length, 1);
    state.dispose();
  });
  test('Answers autosave, back preserves answers, restart resumes, complete score persists', () async {
    final store = FakeFirestoreService();
    var state = await signedInState(store: store);
    await state.addChild(testChild());
    await flush();
    final session = await state.startScreening();
    await state.answer(session.sessionId, true);
    await state.answer(session.sessionId, false);
    expect(store.sessions[session.sessionId]!.currentQuestionIndex, 2);
    await state.back(session.sessionId);
    expect(state.activeSession!.answers.length, 2);
    await state.answer(session.sessionId, true);
    expect(state.activeSession!.answers.length, 2);
    state.dispose();
    state = await signedInState(store: store);
    await flush();
    expect(state.activeSession!.currentQuestionIndex, 2);
    for (var i = 2; i < 40; i++) {
      await state.answer(session.sessionId, false);
    }
    expect(state.sessionById(session.sessionId)!.isComplete, isTrue);
    expect(store.sessions[session.sessionId]!.totalScore, isNull);
    expect(state.activeSession, isNull);
    state.dispose();
  });
  test('Write failure retains answer and retries same session without duplicate answer', () async {
    final store = FakeFirestoreService();
    final state = await signedInState(store: store);
    await state.addChild(testChild());
    await flush();
    final session = await state.startScreening();
    store.sessionFailure = StateError('offline');
    await expectLater(state.answer(session.sessionId, true), throwsStateError);
    expect(state.activeSession!.answers.length, 1);
    expect(state.saveError, isNotNull);
    expect(state.hasUnconfirmedSave, isTrue);
    await expectLater(state.answer(session.sessionId, false), throwsStateError);
    store.sessionFailure = null;
    await state.retrySave(session.sessionId);
    expect(state.saveError, isNull);
    expect(store.sessions.length, 1);
    expect(store.sessions[session.sessionId]!.answers.length, 1);
    state.dispose();
  });
  test('Failed initial session creation resumes the same ID', () async {
    final store = FakeFirestoreService();
    final state = await signedInState(store: store);
    await state.addChild(testChild());
    await flush();
    store.sessionFailure = StateError('offline');
    await expectLater(state.startScreening(), throwsStateError);
    final id = state.activeSession!.sessionId;
    store.sessionFailure = null;
    expect((await state.startScreening()).sessionId, id);
    await state.retrySave(id);
    expect(store.sessions.length, 1);
    state.dispose();
  });
  test(
    'Late profile load cannot leak into a different parent session',
    () async {
      final store = FakeFirestoreService()..parentGate = Completer<void>();
      final auth = FakeAuthService(current: parent);
      final state = testState(auth: auth, store: store);
      state.start();
      await flush();
      auth.emit(
        const AuthUser(
          uid: 'parent-b',
          name: 'Other',
          email: 'other@example.com',
        ),
      );
      await flush();
      store.parentGate!.complete();
      await flush();
      expect(state.user!.uid, 'parent-b');
      expect(state.children, isEmpty);
      state.dispose();
    },
  );
  test(
    'Duplicate submissions are ignored while answer write is in flight',
    () async {
      final store = FakeFirestoreService();
      final state = await signedInState(store: store);
      await state.addChild(testChild());
      await flush();
      final session = await state.startScreening();
      store.saveGate = Completer<void>();
      final pending = state.answer(session.sessionId, true);
      await state.answer(session.sessionId, false);
      expect(state.sessionById(session.sessionId)!.answers.length, 1);
      expect(store.sessionWrites, 2);
      store.saveGate!.complete();
      await pending;
      state.dispose();
    },
  );
  test('Timed-out save is retained and can be retried', () async {
    final store = FakeFirestoreService();
    final state = AppState(
      authService: FakeAuthService(current: parent),
      store: store,
      writeTimeout: const Duration(milliseconds: 20),
    );
    state.start();
    await flush();
    await state.addChild(testChild());
    await flush();
    final session = await state.startScreening();
    store.saveGate = Completer<void>();
    await expectLater(
      state.answer(session.sessionId, true),
      throwsA(isA<TimeoutException>()),
    );
    expect(state.saving, isFalse);
    expect(state.hasUnconfirmedSave, isTrue);
    store.saveGate!.complete();
    await flush();
    store.saveGate = null;
    await state.retrySave(session.sessionId);
    expect(state.hasUnconfirmedSave, isFalse);
    state.dispose();
  });
  test(
    'Read failure supports retry and isolates child session history',
    () async {
      final store = FakeFirestoreService()..readFailure = StateError('offline');
      final state = await signedInState(store: store);
      expect(state.dataError, isNotNull);
      store.readFailure = null;
      state.retryData();
      await flush();
      expect(state.dataError, isNull);
      await state.addChild(testChild(id: 'a'));
      await flush();
      await state.startScreening();
      await state.addChild(testChild(id: 'b'));
      await flush();
      expect(state.sessions, isEmpty);
      state.selectChild('a');
      await flush();
      expect(state.sessions.length, 1);
      state.dispose();
    },
  );
}
