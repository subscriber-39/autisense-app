import 'dart:io';

import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/services/firestore_service.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/routine_time_authority.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/fakes.dart' show testChild;
import '../test/personalized_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android SDK confirms trusted timing in the demo Firebase project',
    (tester) async {
      final firebase = await Firebase.initializeApp(
        name: 'build15-time-demo',
        options: const FirebaseOptions(
          apiKey: 'emulator-only-key',
          appId: '1:123456789:android:abc123',
          messagingSenderId: '123456789',
          projectId: 'demo-autism-care-rules',
        ),
      );
      final auth = FirebaseAuth.instanceFor(app: firebase);
      await auth.useAuthEmulator('10.0.2.2', 9099);
      final db = FirebaseFirestore.instanceFor(app: firebase);
      db.useFirestoreEmulator('10.0.2.2', 8085);
      db.settings = const Settings(persistenceEnabled: false);
      final dir = await Directory.systemTemp.createTemp(
        'autisense-native-time-',
      );
      try {
        final account = await auth.createUserWithEmailAndPassword(
          email:
              'routine-${DateTime.now().microsecondsSinceEpoch}@example.test',
          password: 'local-demo-only',
        );
        final uid = account.user!.uid;
        final cloud = FirebaseFirestoreService(db);
        await cloud.ensureParent(
          AuthUser(uid: uid, name: 'Routine QA', email: ''),
        );
        final child = testChild().ownedBy(uid);
        await cloud.saveChild(child);
        final owner = '$uid/${child.id}';
        final baseline = personalizedFixture(
          parent: uid,
          child: child.id,
          flags: {'motor_02'},
        );
        await cloud.saveSession(baseline);
        final future = DateTime(2040);
        final store = PersonalizedRoutineStore(
          directory: () async => dir,
          timeAuthority: FirestoreRoutineTimeAuthority(db),
        );
        final routine = await store.start(
          owner,
          baseline,
          await ClientActivityCatalog.load(),
          future,
        );
        expect(DateTime.parse(routine.date(1)).year, isNot(2040));
        final activity = routine.activities(1).single;
        await db.disableNetwork();
        await store.record(
          owner,
          routine.id,
          1,
          activity,
          status: 'Participated',
          comfort: 'Comfortable',
          notes: 'Private synthetic note',
          now: future,
        );
        await expectLater(
          store.finish(owner, routine.id, 1, future),
          throwsStateError,
        );
        expect(
          (await store.load(owner)).single.record(1, activity)?['notes'],
          'Private synthetic note',
        );
        await db.enableNetwork();
        final finished = await store.finish(
          owner,
          routine.id,
          1,
          DateTime(2000),
        );
        expect(finished.dayServerVerified(1), true);
        await store.record(
          owner,
          routine.id,
          2,
          activity,
          status: 'Skipped',
          comfort: 'Comfortable',
          notes: '',
          now: future,
        );
        await expectLater(
          store.finish(owner, routine.id, 2, future),
          throwsStateError,
        );
        expect((await store.load(owner)).single.finished.length, 1);
        final receipt = await db
            .doc(
              'parents/$uid/children/${child.id}/routine_time/${routine.timingKey}/days/1',
            )
            .get(const GetOptions(source: Source.server));
        expect(
          receipt.data()!.keys,
          unorderedEquals(['day', 'finalizedAt', 'civilOpening']),
        );
        expect(receipt.metadata.hasPendingWrites, false);
        final legacyDraft = ScreeningSession(
          sessionId: 'postcycle~routine-1~1795867200000000~c2Vzc2lvbi1h',
          childId: child.id,
          parentId: uid,
          startedAt: DateTime.now(),
        );
        expect(await cloud.canOpenAssessment(legacyDraft), false);
        await expectLater(
          cloud.saveSession(legacyDraft),
          throwsA(
            isA<FirebaseException>().having(
              (error) => error.code,
              'code',
              'permission-denied',
            ),
          ),
        );
      } finally {
        await db.enableNetwork();
        await auth.signOut();
        await firebase.delete();
        await dir.delete(recursive: true);
      }
    },
  );
}
