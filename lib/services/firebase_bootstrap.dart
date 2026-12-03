import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/startup/startup_diagnostics.dart';
import '../firebase_options.dart';
import '../state/app_state.dart';
import 'auth_service.dart';
import 'firestore_service.dart';
import '../support/services/support_repository.dart';
import '../support/services/personalized_activity_routine.dart';
import '../support/services/routine_time_authority.dart';

import 'dart:async';

Future<AppState> initializeFirebaseServices() async {
  startupLog('Firebase.initializeApp begin');
  // Always resolve the default app with generated options, including hot restart.
  // No Auth or Firestore instance is accessed before this await completes.
  final app = await timedStartup(
    'Firebase init',
    () =>
        Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
  );
  startupLog('Firebase.initializeApp complete');
  final auth = FirebaseAuth.instanceFor(app: app);
  final db = FirebaseFirestore.instanceFor(app: app);
  db.settings = const Settings(persistenceEnabled: true);
  startupLog('Auth and Firestore services created');
  final state = AppState(
    authService: FirebaseAuthService(auth),
    store: FirebaseFirestoreService(db),
    supportRepository: FirebaseSupportRepository(db),
    personalizedRoutines: PersonalizedRoutineStore(
      timeAuthority: FirestoreRoutineTimeAuthority(db),
    ),
  );
  // Device preferences must not hold authentication behind a platform read.
  unawaited(state.restorePreferences());
  return state;
}
