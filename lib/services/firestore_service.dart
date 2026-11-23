import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/child_profile.dart';
import '../models/screening_session.dart';
import 'auth_service.dart';
import '../ai/models/ml_screening_result.dart';

class StoreSnapshot<T> {
  const StoreSnapshot(
    this.items, {
    this.fromCache = false,
    this.pendingWrites = false,
  });
  final List<T> items;
  final bool fromCache, pendingWrites;
}

abstract interface class FirestoreService {
  Future<AuthUser> ensureParent(AuthUser user);
  Stream<StoreSnapshot<ChildProfile>> watchChildren(String parentId);
  Stream<StoreSnapshot<ScreeningSession>> watchSessions(
    String parentId,
    String childId,
  );
  Future<void> saveChild(ChildProfile child);
  Future<void> saveSession(ScreeningSession session);
  Future<MLScreeningResult?> loadMLResult(ScreeningSession session);
  Future<void> saveMLResult(MLScreeningResult result);
  String newId();
}

class FirebaseFirestoreService implements FirestoreService {
  FirebaseFirestoreService(this.db);
  final FirebaseFirestore db;
  DocumentReference<Map<String, dynamic>> _ml(
    String uid,
    String childId,
    String sessionId,
  ) =>
      _children(uid)
          .doc(childId)
          .collection('screening_sessions')
          .doc(sessionId)
          .collection('ml_results')
          .doc('questionnaire');
  @override
  Future<MLScreeningResult?> loadMLResult(ScreeningSession session) async {
    final snapshot = await _ml(
      session.parentId,
      session.childId,
      session.sessionId,
    ).get(const GetOptions(source: Source.server));
    return snapshot.exists ? MLScreeningResult.fromMap(snapshot.data()!) : null;
  }

  @override
  Future<void> saveMLResult(MLScreeningResult result) => _ml(
    result.parentId,
    result.childId,
    result.sessionId,
  ).set(result.toMap());
  CollectionReference<Map<String, dynamic>> _children(String uid) =>
      db.collection('parents').doc(uid).collection('children');
  @override
  String newId() => db.collection('parents').doc().id;
  @override
  Future<AuthUser> ensureParent(AuthUser user) async {
    final ref = db.collection('parents').doc(user.uid);
    // A returning parent's SDK cache is sufficient for the initial route.
    // The default get waits for the server before falling back to cache, which
    // can consume the entire parent deadline on a cold/offline connection.
    try {
      final cached = await ref
          .get(const GetOptions(source: Source.cache))
          .timeout(const Duration(seconds: 2));
      if (cached.exists) return _parent(cached.data()!, user.uid);
    } on TimeoutException {
      // Continue through the normal bounded server/create path.
    } on FirebaseException catch (error) {
      if (error.code != 'unavailable' && error.code != 'not-found') rethrow;
    }
    // Existing parents can load from the SDK cache while offline. Creation is
    // transactional so retries never replace the original name or createdAt.
    final snapshot = await ref.get();
    if (snapshot.exists) return _parent(snapshot.data()!, user.uid);
    return db.runTransaction((transaction) async {
      final existing = await transaction.get(ref);
      if (existing.exists) return _parent(existing.data()!, user.uid);
      transaction.set(ref, {
        'uid': user.uid,
        'fullName': user.name,
        'email': user.email,
        'phone': user.phone ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return user;
    });
  }

  AuthUser _parent(Map<String, dynamic> data, String uid) => AuthUser(
    uid: uid,
    name: data['fullName'] as String,
    email: data['email'] as String,
    phone: data['phone'] as String?,
  );
  @override
  Stream<StoreSnapshot<ChildProfile>> watchChildren(String parentId) =>
      _children(parentId)
          .snapshots(includeMetadataChanges: true)
          .map(
            (snapshot) => StoreSnapshot(
              snapshot.docs
                  .map((doc) => ChildProfile.fromMap(doc.data()))
                  .toList()
                ..sort((a, b) => a.fullName.compareTo(b.fullName)),
              fromCache: snapshot.metadata.isFromCache,
              pendingWrites: snapshot.metadata.hasPendingWrites,
            ),
          );
  @override
  Stream<StoreSnapshot<ScreeningSession>> watchSessions(
    String parentId,
    String childId,
  ) => _children(parentId)
      .doc(childId)
      .collection('screening_sessions')
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => StoreSnapshot(
          snapshot.docs
              .map((doc) => ScreeningSession.fromMap(doc.data()))
              .toList()
            ..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
          fromCache: snapshot.metadata.isFromCache,
          pendingWrites: snapshot.metadata.hasPendingWrites,
        ),
      );
  @override
  Future<void> saveChild(ChildProfile child) =>
      _children(child.parentId)
          .doc(child.id)
          .set(child.toMap(), SetOptions(merge: true));
  @override
  Future<void> saveSession(ScreeningSession session) =>
      _children(session.parentId)
          .doc(session.childId)
          .collection('screening_sessions')
          .doc(session.sessionId)
          .set(session.toMap());
}
