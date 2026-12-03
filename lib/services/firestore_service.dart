import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/child_profile.dart';
import '../models/screening_session.dart';
import 'auth_service.dart';
import '../ai/models/ml_screening_result.dart';
import '../support/services/personalized_activity_routine.dart';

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

abstract interface class AssessmentEligibilityReader {
  Future<bool> canOpenAssessment(ScreeningSession session);
}

class AssessmentEligibilityException implements Exception {
  const AssessmentEligibilityException();

  static const message =
      'Your routine history is saved. This assessment requires verified eligibility. Check your connection and try again.';
}

class FirebaseFirestoreService
    implements FirestoreService, AssessmentEligibilityReader {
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
  Future<void> saveSession(ScreeningSession session) async {
    final ref = _children(session.parentId)
        .doc(session.childId)
        .collection('screening_sessions')
        .doc(session.sessionId);
    final data = session.toMap();
    if (!session.isComplete ||
        !PersonalizedRoutine.isAssessmentSessionId(session.sessionId)) {
      await ref.set(data);
      return;
    }
    await db.runTransaction((transaction) async {
      final saved = (await transaction.get(ref)).data();
      if (saved == null || saved['isComplete'] != true) {
        transaction.set(ref, data);
        return;
      }
      // A retry after a lost acknowledgement needs no second write.
      final savedFields = Map<String, dynamic>.of(saved);
      final submittedFields = Map<String, dynamic>.of(data);
      final savedAnswers = savedFields.remove('answers');
      final submittedAnswers = submittedFields.remove('answers') as List;
      if (!mapEquals(savedFields, submittedFields) ||
          savedAnswers is! List ||
          savedAnswers.length != submittedAnswers.length) {
        throw StateError('This assessment is already complete.');
      }
      for (var i = 0; i < savedAnswers.length; i++) {
        if (!mapEquals(savedAnswers[i] as Map, submittedAnswers[i] as Map)) {
          throw StateError('This assessment is already complete.');
        }
      }
    });
  }

  @override
  Future<bool> canOpenAssessment(ScreeningSession session) async {
    final child = _children(session.parentId).doc(session.childId);
    final parts = session.sessionId.split('~');
    if (parts.length != 4) return false;
    final key = parts[1];
    const server = GetOptions(source: Source.server);
    if (RegExp(r'^v_[0-9a-f]{64}$').hasMatch(key) &&
        parts[2] == '1' &&
        parts[3] == 'v1') {
      final snapshot = await child
          .collection('routine_time')
          .doc(key)
          .collection('days')
          .doc('15')
          .get(server);
      final data = snapshot.data();
      return !snapshot.metadata.isFromCache &&
          !snapshot.metadata.hasPendingWrites &&
          data?['day'] == 15 &&
          data?['finalizedAt'] is Timestamp;
    }
    if (!RegExp(r'^routine-[1-9][0-9]*$').hasMatch(key) ||
        !RegExp(r'^[0-9]+$').hasMatch(parts[2]) ||
        !RegExp(r'^[-A-Za-z0-9_=]+$').hasMatch(parts[3])) {
      return false;
    }
    final snapshot = await child
        .collection('legacy_assessment_grants')
        .doc(key)
        .get(server);
    final grant = snapshot.data();
    return !snapshot.metadata.isFromCache &&
        !snapshot.metadata.hasPendingWrites &&
        grant?['parentId'] == session.parentId &&
        grant?['childId'] == session.childId &&
        grant?['cycleId'] == key &&
        grant?['sessionId'] == session.sessionId;
  }
}
