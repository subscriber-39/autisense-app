// SDK interface doubles are confined to these cache-policy tests.
// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/services/firestore_service.dart';

class ParentSnapshot implements DocumentSnapshot<Map<String, dynamic>> {
  ParentSnapshot(this.value);
  final Map<String, dynamic>? value;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ParentReference implements DocumentReference<Map<String, dynamic>> {
  ParentReference({this.cacheError});
  final FirebaseException? cacheError;
  final sources = <Source>[];
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    final source = options?.source ?? Source.serverAndCache;
    sources.add(source);
    if (source == Source.cache && cacheError != null) throw cacheError!;
    return ParentSnapshot({
      'fullName': 'Fixture parent',
      'email': 'fixture@example.com',
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ParentCollection implements CollectionReference<Map<String, dynamic>> {
  ParentCollection(this.reference);
  final ParentReference reference;
  final requestedIds = <String?>[];
  String? get requestedId => requestedIds.lastOrNull;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    requestedIds.add(path);
    return reference;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ParentDatabase implements FirebaseFirestore {
  ParentDatabase(this.parents);
  final ParentCollection parents;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    expect(path, 'parents');
    return parents;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const user = AuthUser(
    uid: 'fixture-owner',
    name: 'Fixture',
    email: 'fixture@example.com',
  );
  test(
    'Returning parent uses own cached document without waiting for server',
    () async {
      final reference = ParentReference();
      final collection = ParentCollection(reference);
      final parent = await FirebaseFirestoreService(ParentDatabase(collection))
          .ensureParent(user);
      expect(collection.requestedId, user.uid);
      expect(parent.uid, user.uid);
      expect(parent.name, 'Fixture parent');
      expect(reference.sources, [Source.cache]);
    },
  );
  test('Unavailable cache falls back to existing server read', () async {
    final reference = ParentReference(
      cacheError: FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      ),
    );
    final service = FirebaseFirestoreService(
      ParentDatabase(ParentCollection(reference)),
    );
    expect((await service.ensureParent(user)).uid, user.uid);
    expect(reference.sources, [Source.cache, Source.serverAndCache]);
  });
  test(
    'Cache permission error is surfaced rather than hidden by fallback',
    () async {
      final reference = ParentReference(
        cacheError: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        ),
      );
      final service = FirebaseFirestoreService(
        ParentDatabase(ParentCollection(reference)),
      );
      await expectLater(
        service.ensureParent(user),
        throwsA(isA<FirebaseException>()),
      );
      expect(reference.sources, [Source.cache]);
    },
  );
}
