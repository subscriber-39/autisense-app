# Startup Connecting fix — September 9, 2026

## Confirmed cause

This was a stale Flutter route, not a Firebase request that remained pending in the reproduced run.

Previously, `AutismCareApp.build` returned `MaterialApp` while `state == null`, then changed its root to `AppScope(child: MaterialApp(...))` after asynchronous service initialization. Both MaterialApps used the same global Navigator key. Reparenting that navigator preserved its existing home route, whose builder remained associated with the old WidgetsApp and its loading widget.

On the emulator, diagnostic logs showed `Firebase.initializeApp` beginning at 03:23:48 and finishing at 03:23:52. Service creation and auth subscription completed, and `initialize` reached its end with `mounted=true` at 03:23:53. An Android UI hierarchy capture taken afterward still contained `Connecting / Preparing account services...`. A widget regression test reproduced the same outcome when a delayed bootstrap completed after the splash. That test failed before the root-structure fix and passes afterward.

The Phase 1/2 tests injected an already available AppState or failed setup immediately. They did not exercise a successful asynchronous bootstrap that crossed this root transition.

## Fix and safeguards

- `AppScope → MaterialApp → Navigator` is present from the first frame. The scope accepts a null notifier during bootstrap; screens that need AppState are only shown after it is ready. No keyed navigator is moved between different root structures.
- Bootstrap has explicit loading, ready, and failed states. A 15-second deadline replaces endless initialization with a visible retry screen.
- `initializeFirebaseServices` awaits `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` before creating Auth or Firestore instances, scoped to that Firebase app. Generated project options and Android configuration were preserved.
- Retrying a pending initialization reuses that operation. A completed failure starts a fresh attempt. Late completion after disposal releases the owned AppState.
- The first auth event has a 12-second deadline. Null means signed out and opens onboarding/auth. A stream error, closed stream without an event, or silent stream produces a visible session-restoration error with Retry. A timeout is not interpreted as proof that the user is signed out.
- Signed-in users load the parent profile with the existing 12-second request timeout. Errors now use startup-specific wording and show Firebase plugin/error codes instead of a generic save message. Successful parent load opens Home and loads children.
- Initial child/history snapshots each have a 12-second deadline; failures stop their loading indicators and expose Retry on Home/Screening. The deadline applies only to the first event, not ordinary inactivity of a live subscription. Late snapshots can recover the view.
- Auth, parent, child-selection and retry generation checks reject stale callbacks. Account changes still clear personal UI state and close child/questionnaire routes.
- Debug builds log stage transitions, signed-in/signed-out status, error codes and short stack traces using `[startup]`. They do not log passwords, tokens, UIDs, emails, or child records.

## Verification

- `flutter analyze`: no issues. `flutter test`: all 44 tests passed.
- Final Android launch: `flutter run -d emulator-5554 --debug --no-dds --no-resident` completed successfully. The local DDS debugger connection failed on an earlier attempt even though the app launched; disabling DDS for the verification run resolved that tooling issue without changing Firebase or Android configuration.
- A regression test first failed with the original conditional AppScope root and passed after the fix.
- Startup tests cover delayed success into onboarding/Home, bootstrap timeout, failed initialization/retry, a pending-operation retry, native timeout failure/retry, disposal, auth timeout/errors/empty streams, parent timeout/recovery, and silent child/history streams.
- Emulator logs after the fix show `Firebase.initializeApp complete`, `Service bootstrap ready`, and `Auth event: signed out`. Android UI inspection confirms `Understand Early Signs` rather than the Connecting screen.
- Real signed-out startup is verified on the configured Firebase project. Signed-in parent/child loading and failures are covered using injected test services; no test account or child data was created in the live project.

The existing setup text in PHASE_2.md describes the earlier unconfigured handoff; the project is now configured. No further Firebase Console configuration is required for this navigation fix.

References: [Firebase initialization](https://firebase.google.com/docs/flutter/setup), [Firebase auth-state listeners](https://firebase.google.com/docs/auth/flutter/start).
