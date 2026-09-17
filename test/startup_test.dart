import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/app.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/services/firestore_service.dart';

import 'fakes.dart';

class ControlledAuth extends FakeAuthService {
  @override
  Stream<AuthUser?> get authChanges => changes.stream;
}

class SilentStore extends FakeFirestoreService {
  final childEvents = StreamController<StoreSnapshot<ChildProfile>>.broadcast();
  final sessionEvents =
      StreamController<StoreSnapshot<ScreeningSession>>.broadcast();
  @override
  Stream<StoreSnapshot<ChildProfile>> watchChildren(String uid) =>
      childEvents.stream;
  @override
  Stream<StoreSnapshot<ScreeningSession>> watchSessions(
    String uid,
    String id,
  ) => sessionEvents.stream;
}

class TrackedState extends AppState {
  TrackedState()
    : super(authService: FakeAuthService(), store: FakeFirestoreService());
  bool wasDisposed = false;
  @override
  void dispose() {
    wasDisposed = true;
    super.dispose();
  }
}

Future<void> retry(WidgetTester tester) async {
  await tester.tap(find.text('Retry'));
  await tester.pump();
}

Future<void> removeApp(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(const SizedBox());
  state.dispose();
}

void main() {
  testWidgets(
    'Bootstrap grace accepts slow success without error or duplicate initialization',
    (tester) async {
      final gate = Completer<AppState>();
      var calls = 0;
      await tester.pumpWidget(
        AutismCareApp(
          startupTimeout: const Duration(seconds: 1),
          startupGrace: const Duration(seconds: 2),
          initializeServices: () {
            calls++;
            return gate.future;
          },
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Retry'), findsNothing);
      gate.complete(testState());
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
      expect(calls, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Bootstrap hard deadline remains bounded after grace and late success recovers',
    (tester) async {
      final gate = Completer<AppState>();
      await tester.pumpWidget(
        AutismCareApp(
          startupTimeout: const Duration(seconds: 1),
          startupGrace: const Duration(seconds: 2),
          initializeServices: () => gate.future,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Retry'), findsOneWidget);
      gate.complete(testState());
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Late parent success recovers without Retry', (tester) async {
    final gate = Completer<void>();
    final store = FakeFirestoreService()..parentGate = gate;
    final state = AppState(
      authService: FakeAuthService(current: parent),
      store: store,
      writeTimeout: const Duration(seconds: 3),
    );
    await tester.pumpWidget(AutismCareApp(state: state));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Unable to load your account'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Unable to load your account'), findsNothing);
    expect(find.text('Hello, Aisha'), findsOneWidget);
    await removeApp(tester, state);
  });

  test(
    'Preference restoration emits an update without starting Auth',
    () async {
      SharedPreferences.setMockInitialValues({
        'care.language': 'ur',
        'care.theme': 'dark',
      });
      final state = testState();
      var updates = 0;
      state.addListener(() => updates++);
      await state.restorePreferences();
      expect(state.language, AppLanguage.urdu);
      expect(state.themeMode, ThemeMode.dark);
      expect(state.authReady, isFalse);
      expect(updates, 1);
      state.dispose();
    },
  );
  test('A newer preference choice wins over pending restoration', () async {
    SharedPreferences.setMockInitialValues({
      'care.language': 'en',
      'care.theme': 'light',
    });
    final state = testState();
    final pending = state.restorePreferences();
    state.setLanguage(AppLanguage.urdu);
    await pending;
    expect(state.language, AppLanguage.urdu);
    state.dispose();
  });

  testWidgets('Late bootstrap success leaves timeout screen without Retry', (
    tester,
  ) async {
    final completion = Completer<AppState>();
    var calls = 0;
    await tester.pumpWidget(
      AutismCareApp(
        startupTimeout: const Duration(seconds: 3),
        initializeServices: () {
          calls++;
          return completion.future;
        },
      ),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Account services unavailable'), findsOneWidget);
    completion.complete(testState());
    await tester.pumpAndSettle();
    expect(find.text('Understand Early Signs'), findsOneWidget);
    expect(find.text('Account services unavailable'), findsNothing);
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('A native timeout failure can start a fresh attempt', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      AutismCareApp(
        initializeServices: () async {
          if (++calls == 1) throw TimeoutException('Native request ended');
          return testState();
        },
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Account services unavailable'), findsOneWidget);
    await retry(tester);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Understand Early Signs'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Async bootstrap replaces the loading route with onboarding', (
    tester,
  ) async {
    final completer = Completer<AppState>();
    await tester.pumpWidget(
      AutismCareApp(initializeServices: () => completer.future),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Preparing account services...'), findsOneWidget);
    completer.complete(testState());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Preparing account services...'), findsNothing);
    expect(find.text('Understand Early Signs'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Hung bootstrap times out; retry reuses the pending native operation',
    (tester) async {
      final completer = Completer<AppState>();
      var calls = 0;
      await tester.pumpWidget(
        AutismCareApp(
          startupTimeout: const Duration(seconds: 3),
          initializeServices: () {
            calls++;
            return completer.future;
          },
        ),
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('Account services unavailable'), findsOneWidget);
      expect(find.textContaining('took too long'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await retry(tester);
      expect(calls, 1);
      completer.complete(testState());
      await tester.pumpAndSettle();
      expect(find.text('Understand Early Signs'), findsOneWidget);
      expect(calls, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Firebase failure shows friendly guidance and a successful retry leaves the gate',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        AutismCareApp(
          initializeServices: () async {
            if (++calls == 1) {
              throw FirebaseException(
                plugin: 'core',
                code: 'test-initialization-failed',
              );
            }
            return testState();
          },
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('We could not complete that request'),
        findsOneWidget,
      );
      await retry(tester);
      await tester.pumpAndSettle();
      expect(find.text('Understand Early Signs'), findsOneWidget);
      expect(calls, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Late bootstrap completion after unmount disposes its owned state',
    (tester) async {
      final completer = Completer<AppState>();
      final state = TrackedState();
      await tester.pumpWidget(
        AutismCareApp(initializeServices: () => completer.future),
      );
      await tester.pumpWidget(const SizedBox());
      completer.complete(state);
      await tester.pump();
      expect(state.wasDisposed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Silent auth times out visibly; retry and signed-out event open onboarding',
    (tester) async {
      final auth = ControlledAuth();
      final state = AppState(
        authService: auth,
        store: FakeFirestoreService(),
        startupTimeout: const Duration(seconds: 3),
      );
      await tester.pumpWidget(AutismCareApp(state: state));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('Restoring your session...'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('Unable to restore your session'), findsOneWidget);
      expect(state.authReady, isFalse);
      await retry(tester);
      auth.emit(null);
      await tester.pumpAndSettle();
      expect(find.text('Understand Early Signs'), findsOneWidget);
      await removeApp(tester, state);
      await auth.changes.close();
    },
  );
  testWidgets(
    'Auth errors are visible and a late null event recovers the screen',
    (tester) async {
      final auth = ControlledAuth();
      final state = AppState(authService: auth, store: FakeFirestoreService());
      await tester.pumpWidget(AutismCareApp(state: state));
      await tester.pump();
      auth.changes.addError(
        FirebaseException(
          plugin: 'firebase_auth',
          code: 'network-request-failed',
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Check your internet connection and retry'),
        findsOneWidget,
      );
      auth.emit(null);
      await tester.pumpAndSettle();
      expect(find.text('Understand Early Signs'), findsOneWidget);
      await removeApp(tester, state);
      await auth.changes.close();
    },
  );
  testWidgets(
    'Auth stream closing without a first event is an error, not endless loading',
    (tester) async {
      final auth = ControlledAuth();
      final state = AppState(authService: auth, store: FakeFirestoreService());
      await tester.pumpWidget(AutismCareApp(state: state));
      await tester.pump();
      await auth.changes.close();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Unable to restore your session'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await removeApp(tester, state);
    },
  );
  testWidgets(
    'Async restored login reaches Home with children and no onboarding',
    (tester) async {
      final gate = Completer<AppState>();
      final store = FakeFirestoreService();
      store.children['parent-a/child-a'] = testChild();
      await tester.pumpWidget(
        AutismCareApp(initializeServices: () => gate.future),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      gate.complete(
        testState(
          auth: FakeAuthService(current: parent),
          store: store,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hello, Aisha'), findsOneWidget);
      expect(find.text('Ali'), findsOneWidget);
      expect(find.text('Understand Early Signs'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Hung parent load times out and retries to Home', (tester) async {
    final store = FakeFirestoreService()..parentGate = Completer<void>();
    final state = AppState(
      authService: FakeAuthService(current: parent),
      store: store,
      writeTimeout: const Duration(seconds: 3),
    );
    await tester.pumpWidget(AutismCareApp(state: state));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Loading your parent profile...'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Unable to load your account'), findsOneWidget);
    expect(
      find.textContaining('Parent profile loading took too long'),
      findsOneWidget,
    );
    store.parentGate!.complete();
    await retry(tester);
    await tester.pumpAndSettle();
    expect(find.text('Hello, Aisha'), findsOneWidget);
    await removeApp(tester, state);
  });
  testWidgets(
    'Silent child and history streams stop loading and recover on late data',
    (tester) async {
      final store = SilentStore();
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
        startupTimeout: const Duration(seconds: 3),
      );
      await tester.pumpWidget(AutismCareApp(state: state));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(state.loadingChildren, isFalse);
      expect(state.dataError, contains('took too long'));
      expect(find.text('Hello, Aisha'), findsOneWidget);
      store.childEvents.add(StoreSnapshot([testChild()]));
      await tester.pump();
      expect(state.dataError, isNull);
      expect(state.loadingSessions, isTrue);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(state.loadingSessions, isFalse);
      expect(state.sessionError, contains('took too long'));
      store.sessionEvents.add(const StoreSnapshot([]));
      await tester.pumpAndSettle();
      expect(state.sessionError, isNull);
      await removeApp(tester, state);
      await store.childEvents.close();
      await store.sessionEvents.close();
    },
  );
}
