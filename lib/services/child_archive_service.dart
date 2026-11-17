import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract interface class ChildArchiveStore {
  Future<void> setArchived(String parentId, String childId, bool archived);
}

/// Reversible profile visibility only: no records or photos are deleted.
class FirebaseChildArchiveStore implements ChildArchiveStore {
  FirebaseChildArchiveStore({FirebaseFirestore? db, FirebaseAuth? auth})
    : db = db ?? FirebaseFirestore.instance,
      auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore db;
  final FirebaseAuth auth;

  @override
  Future<void> setArchived(
    String parentId,
    String childId,
    bool archived,
  ) async {
    if (auth.currentUser?.uid != parentId ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(childId)) {
      throw StateError('Child owner mismatch');
    }
    final ref = db
        .collection('parents')
        .doc(parentId)
        .collection('children')
        .doc(childId);
    // Firestore transactions require a server connection, never queue an
    // uncertain offline archive/restore. Rules enforce the same ownership.
    // Check the server BEFORE starting a transaction: an offline SDK transaction
    // can apply a local mutation before failing and later synchronize it.
    await ref
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 5));
    await db
        .runTransaction((tx) async {
          final record = await tx.get(ref);
          if (auth.currentUser?.uid != parentId ||
              !record.exists ||
              record.data()?['parentId'] != parentId ||
              record.data()?['id'] != childId) {
            throw StateError('Child owner mismatch');
          }
          tx.update(ref, {'archived': archived});
        })
        .timeout(const Duration(seconds: 12));
    final saved = await ref
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 12));
    if (auth.currentUser?.uid != parentId ||
        saved.data()?['archived'] != archived) {
      throw StateError('Archive status is not confirmed');
    }
  }
}
