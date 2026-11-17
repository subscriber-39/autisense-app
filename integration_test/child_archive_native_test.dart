import 'package:autism_care_app/models/child_profile.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/auth_service.dart';
import 'package:autism_care_app/services/child_archive_service.dart';
import 'package:autism_care_app/services/firestore_service.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/widgets/child_archive_action.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/fakes.dart' show testChild;
import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Spark archive/restore through actual Android SDK and emulator rules preserves records',
    (t) async {
      final firebase = await Firebase.initializeApp(
        name: 'build13-archive-qa',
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
      // Each run owns fresh emulator-only fixtures; never reuse a prior failed run.
      await auth.signOut();
      final uid = (await auth.signInAnonymously()).user!.uid;
      final store = FirebaseFirestoreService(db);
      await store.ensureParent(
        AuthUser(uid: uid, name: 'Synthetic QA', email: ''),
      );
      final child = testChild().ownedBy(uid);
      final sibling = ChildProfile.fromMap({...child.toMap(), 'id': 'sibling'});
      await store.saveChild(child);
      await store.saveChild(sibling);
      final session = ScreeningSession(
        sessionId: 'archive-history',
        childId: child.id,
        parentId: uid,
        startedAt: DateTime.now(),
      );
      await store.saveSession(session);
      final childRef = db.doc('parents/$uid/children/${child.id}');
      final originalSession =
          (await childRef
                  .collection('screening_sessions')
                  .doc(session.sessionId)
                  .get())
              .data();
      final archives = FirebaseChildArchiveStore(db: db, auth: auth);
      final app = AppState(
        authService: FirebaseAuthService(auth),
        store: store,
        archiveStore: archives,
      )..start();
      Future<void> wait(bool Function() ready) async {
        for (var i = 0; i < 150 && !ready(); i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(ready(), true);
      }

      await wait(() => app.children.length == 2);
      app.selectChild(child.id);
      await t.pumpWidget(
        AppScope(
          state: app,
          child: host(Scaffold(body: ChildArchiveAction(child: child))),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Archive Child'));
      await t.pumpAndSettle();
      expect(find.textContaining('does not delete'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Archive Child'));
      await wait(() => app.archivedChildren.length == 1);
      expect(app.children.single.id, sibling.id);
      expect(app.selectedChild?.id, sibling.id);
      expect(
        (await childRef.get(const GetOptions(source: Source.server)))
            .data()?['archived'],
        true,
      );
      expect(
        (await childRef
                .collection('screening_sessions')
                .doc(session.sessionId)
                .get())
            .data(),
        originalSession,
      );
      // Normal profile updates merge; they must not erase archive metadata.
      await store.saveChild(child);
      expect((await childRef.get()).data()?['archived'], true);
      await t.pumpWidget(
        AppScope(state: app, child: host(const ArchivedChildrenScreen())),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Restore Child'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Restore Child'));
      await wait(
        () => app.archivedChildren.isEmpty && app.children.length == 2,
      );
      expect(
        (await childRef.get(const GetOptions(source: Source.server)))
            .data()?['archived'],
        false,
      );
      await expectLater(
        archives.setArchived('foreign-parent', child.id, true),
        throwsStateError,
      );
      await db.disableNetwork();
      await expectLater(
        archives.setArchived(uid, child.id, true),
        throwsA(anything),
      );
      await db.enableNetwork();
      expect(
        (await childRef.get(const GetOptions(source: Source.server)))
            .data()?['archived'],
        false,
      );
      expect((await db.doc('parents/$uid').get()).exists, true);
      expect(
        (await db.doc('parents/$uid/children/sibling').get()).exists,
        true,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      app.dispose();
      await auth.signOut();
      await db.terminate();
      await firebase.delete();
    },
  );
}
