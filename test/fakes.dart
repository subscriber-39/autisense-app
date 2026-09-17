import 'dart:async';

import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/services/firestore_service.dart';
import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/services/screening_service.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';

const parent = AuthUser(
  uid: 'parent-a',
  name: 'Aisha',
  email: 'aisha@example.com',
);

class FakeAuthService implements AuthService {
  FakeAuthService({this.current});
  AuthUser? current;
  final changes = StreamController<AuthUser?>.broadcast();
  Object? failure;
  int signInCalls = 0, registerCalls = 0, resetCalls = 0;
  Completer<void>? gate;
  @override
  Stream<AuthUser?> get authChanges async* {
    yield current;
    yield* changes.stream;
  }

  void emit(AuthUser? user) {
    current = user;
    changes.add(user);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
    final user = AuthUser(uid: 'parent-a', name: 'Parent', email: email);
    emit(user);
    return user;
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    registerCalls++;
    if (failure != null) throw failure!;
    final user = AuthUser(
      uid: 'parent-a',
      name: name,
      email: email,
      phone: phone,
    );
    emit(user);
    return user;
  }

  @override
  Future<void> resetPassword(String email) async {
    resetCalls++;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> signOut() async {
    emit(null);
  }
}

class FakeFirestoreService implements FirestoreService {
  final mlResults = <String, MLScreeningResult>{};
  @override
  Future<MLScreeningResult?> loadMLResult(ScreeningSession session) async =>
      mlResults['${session.parentId}/${session.childId}/${session.sessionId}'];
  @override
  Future<void> saveMLResult(MLScreeningResult result) async {
    mlResults['${result.parentId}/${result.childId}/${result.sessionId}'] =
        MLScreeningResult.fromMap(result.toMap());
  }

  final parents = <String, AuthUser>{};
  final children = <String, ChildProfile>{};
  final sessions = <String, ScreeningSession>{};
  final changes = StreamController<void>.broadcast();
  Object? parentFailure, childFailure, sessionFailure, readFailure;
  Completer<void>? parentGate, saveGate;
  int sessionWrites = 0, childWrites = 0, counter = 0;
  bool fromCache = false;
  @override
  String newId() => 'document-${++counter}';
  @override
  Future<AuthUser> ensureParent(AuthUser user) async {
    if (parentGate != null) await parentGate!.future;
    if (parentFailure != null) throw parentFailure!;
    return parents.putIfAbsent(user.uid, () => user);
  }

  StoreSnapshot<ChildProfile> _children(String uid) => StoreSnapshot(
    children.values.where((c) => c.parentId == uid).toList(),
    fromCache: fromCache,
  );
  StoreSnapshot<ScreeningSession> _sessions(String uid, String id) =>
      StoreSnapshot(
        sessions.values
            .where((s) => s.parentId == uid && s.childId == id)
            .toList()
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
        fromCache: fromCache,
      );
  @override
  Stream<StoreSnapshot<ChildProfile>> watchChildren(String uid) async* {
    if (readFailure != null) throw readFailure!;
    yield _children(uid);
    yield* changes.stream.map((_) => _children(uid));
  }

  @override
  Stream<StoreSnapshot<ScreeningSession>> watchSessions(
    String uid,
    String id,
  ) async* {
    if (readFailure != null) throw readFailure!;
    yield _sessions(uid, id);
    yield* changes.stream.map((_) => _sessions(uid, id));
  }

  @override
  Future<void> saveChild(ChildProfile child) async {
    childWrites++;
    if (childFailure != null) throw childFailure!;
    children['${child.parentId}/${child.id}'] = ChildProfile.fromMap(
      child.toMap(),
    );
    changes.add(null);
  }

  @override
  Future<void> saveSession(ScreeningSession session) async {
    sessionWrites++;
    if (saveGate != null) await saveGate!.future;
    if (sessionFailure != null) throw sessionFailure!;
    sessions[session.sessionId] = ScreeningSession.fromMap(session.toMap());
    changes.add(null);
  }
}

ChildProfile testChild({String id = 'child-a', String uid = 'parent-a'}) =>
    ChildProfile(
      id: id,
      parentId: uid,
      fullName: 'Ali',
      dateOfBirth: DateTime(DateTime.now().year - 3, 1, 1),
      gender: ChildGender.male,
      familyHistory: HistoryAnswer.unknown,
      previousDiagnosis: HistoryAnswer.no,
      primaryLanguage: ChildLanguage.urdu,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
AppState testState({FakeAuthService? auth, FakeFirestoreService? store}) =>
    AppState(
      screeningService: ScreeningService(allowDevelopmentScoring: true),
      authService: auth ?? FakeAuthService(),
      store: store ?? FakeFirestoreService(),
    );
Future<void> flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.value();
  }
}

Future<AppState> signedInState({FakeFirestoreService? store}) async {
  final state = testState(
    auth: FakeAuthService(current: parent),
    store: store,
  );
  state.start();
  await flush();
  return state;
}
