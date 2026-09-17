# Phase 2 — Firebase-ready persistence and development screening

## Status

Application code is implemented in the existing project. No Firebase project exists yet, so live Firebase operations require the setup below. The normal entry point shows the two-second splash followed by a retryable setup screen. Production code has no demo-auth fallback.

`lib/firebase_options.dart` contains `YOUR_FIREBASE_PROJECT_ID` as an explicit placeholder and throws before initialization. It never connects to an invented project. FlutterFire replaces this file with actual platform configuration. No passwords, service-account keys, or private credentials are committed.

## Exact Firebase setup steps

1. Visit https://console.firebase.google.com/ and sign in with the account that will own the project.
2. Choose **Create a project / Add project**, enter a name such as **Autism Care**, and choose a unique project ID. Write down the actual ID; substitute it for `YOUR_FIREBASE_PROJECT_ID` below. Analytics is optional and unused in this phase. Finish project creation.
3. Open **Build > Authentication**, select **Get started**, then **Sign-in method / Sign-in providers**. Enable **Email/Password**, save, and leave email-link sign-in disabled. Password reset uses this provider. Review **Authentication > Templates > Password reset** to customize the email if desired.
4. Open **Build > Firestore Database**, choose **Create database**, select **Standard edition / native Firestore** where offered, use the **(default)** database, and select an appropriate region for your users. Start with **Production mode** (locked rules). This app does not use a named database or MongoDB compatibility.
5. In **Project settings > General > Your apps**, register an **Android** app with package name **com.example.autism_care_app**, matching the existing Gradle configuration. A nickname is optional. Download `google-services.json` into `android/app/google-services.json` if offered. FlutterFire can also register/match this Android app. Do not change the existing application ID just to configure Firebase.
6. In PowerShell, inside the existing `autism_care_app` folder, install/sign into the CLIs if needed:

   ```powershell
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   flutterfire configure --project=YOUR_FIREBASE_PROJECT_ID --platforms=android
   ```

   If `flutterfire` is not recognized, add `%LOCALAPPDATA%\Pub\Cache\bin` to your user PATH and reopen the terminal. Select the Android app above if prompted. Allow the CLI to replace **lib/firebase_options.dart** and generate matching platform configuration. The entry point already uses `DefaultFirebaseOptions.currentPlatform`. Never put private service-account keys in the mobile app. Rerun FlutterFire when adding another platform.

7. Open **Firestore Database > Rules**. Review and paste the complete block from **FIRESTORE_RULES.md**, then click **Publish** yourself. Rules were not deployed automatically. Do not leave permissive test-mode rules in place. Perform the ownership checks in that document before entering real child data.
8. Rebuild the existing project:

   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   flutter run -d emulator-5554
   ```

   Changing Firebase configuration requires a full restart/rebuild. Retry on the setup screen cannot create a project. If the device ID differs, use `flutter devices` and substitute it.

9. Verify the live connection: register a test parent, confirm `parents/{uid}` in Firestore, register a child, answer several questions, close and reopen the app, and verify restored authentication and **Resume Screening**. Complete all 40 questions and inspect the completion/result document. Test password reset, logout, a second parent's isolation, airplane-mode drafts, reconnection, and rule-denied writes.

References: [FlutterFire setup](https://firebase.google.com/docs/flutter/setup), [email/password auth](https://firebase.google.com/docs/auth/flutter/password-auth), [Firestore offline behavior](https://firebase.google.com/docs/firestore/manage-data/enable-offline).

## Architecture and authentication

- `AutismCareApp` initializes Firebase and injects `FirebaseAuthService`, `FirebaseFirestoreService`, and `ScreeningService` into `AppState`.
- `AuthService` exposes auth-state changes, registration, login, reset email, and sign-out. Fakes exist only under `test/`.
- Registration retains inline validation. Firebase creates the Auth account, then a transaction creates the Firestore parent document before Home becomes available. Full name and optional phone are parent metadata; phone is not a verified sign-in credential.
- If parent creation fails after Auth succeeds, the recovery screen offers Retry and Log out. Retry retains submitted metadata in memory and reuses the same UID. Login also repairs a missing parent document. If the app is killed before metadata was saved, unsaved name/phone details may need a future profile-edit screen; no extra local personal-data file is created.
- Restored Firebase sessions bypass onboarding/auth after splash. Signed-out users receive onboarding/auth; logout within a running app returns directly to auth. Language and signed-out onboarding completion remain in-memory Phase 1 preferences.
- UID changes cancel listeners and clear in-memory data. Generation checks discard late account/child responses. Open questionnaire/child routes close on account changes.

## Firestore collections

```text
parents/{parentId}
  uid, fullName, email, phone, createdAt
  children/{childId}
    id, parentId, fullName, dateOfBirth, ageYears, ageMonths, gender,
    familyAsdHistory, previousDiagnosis, primaryLanguage, medicalConditions,
    createdAt, updatedAt
    screening_sessions/{sessionId}
      sessionId, childId, parentId, startedAt, completedAt, isComplete,
      currentQuestionIndex, answers, totalScore, provisionalSeverity,
      questionnaireVersion, classifierVersion
```

Dates serialize as Firestore timestamps. Parent creation uses a server timestamp; other dates use device timestamps. Each answer stores questionNumber, domain, questionText, response (boolean), and answeredAt. Stored ages are snapshots at save time; display age is recalculated. Eligibility remains the second birthday through the day before the sixth birthday.

Listeners load children for the signed-in UID and history for the active child. History sorts in memory; these queries need no composite index. Multiple children are supported. Active selection is not persisted across restarts. Editing/deletion UI and repository operations remain later work.

## Screening and placeholder scoring

There are 40 original project-placeholder Yes/No questions: 10 each in Social, Speech, Cognitive, and Motor. No SRS or clinically approved wording was supplied. The introduction, questionnaire, and results disclose this.

A new session gets a Firestore ID. Existing incomplete sessions offer Resume Screening. Back preserves answers and saves the changed position. Each selection replaces the answer with the same question number, advances the index, updates memory immediately, and writes the session. Duplicate submissions are blocked while saving. Answer 40 completes and scores the session.

Results include child name, a neutral provisional-label banner, score, development/clinical notices, Continue to Progress, and Return Home. Home, Screening, and Progress show status/history for the selected child.

`ScreeningClassifier` is replaceable without rewriting the UI. `DevelopmentScreeningClassifier` requires all 40 unique questions. Every Yes in the current wording equals one test point.

| Score | Provisional development label |
| --- | --- |
| 0–7 | No ASD Indicators |
| 8–15 | Mild |
| 16–25 | Moderate |
| 26–40 | Severe |

**Development placeholder scoring — not the final ML model.** These arbitrary thresholds only demonstrate the software. They do not diagnose autism, determine clinical severity, or rule out autism. Results explicitly explain that even “No ASD Indicators” is not clinical reassurance. Questionnaire/classifier versions are stored. TFLite and facial scanning are absent.

## Offline behavior and limitations

- Native Firestore persistence supplies the device cache and queued writes. There are no separate child-data JSON files, preferences, or database packages. Application code never persists passwords; Firebase manages its session tokens.
- Reads disclose cached/pending data. Save confirmation times out after 12 seconds. The draft remains in memory with the same ID; Retry resubmits current content. Timeout does not cancel an SDK queued write, which may complete on reconnection.
- Native cached drafts can resume on the same device. Clearing storage, reinstalling, cache eviction, or using another device cannot recover changes that never reached Firestore. First-time registration/parent creation requires a connection.
- Logout clears UI state, not Firebase's device cache or cloud records. SDK writes remain queued for their owning UID. Device access controls matter when testing sensitive data.
- Concurrent edits across devices use Firestore's last-write-wins behavior. Conflict resolution and server-side enforcement of one active session remain later work. The UI reuses an incomplete session in the loaded history.
- Rules enforce ownership/basic shapes, not clinical validity or authoritative scoring. Live Firebase and rules execution remain unverified until a project is configured.

## Tests and validation

Injected fakes cover Phase 1 navigation/accessibility; login/register validation; reset email feedback; friendly Firebase errors; restored sessions; child serialization/age boundaries; parent isolation; partial parent-write recovery; failed child saves; question progression/Back; answer persistence; restart/resume; duplicate submissions; failed/timeout save retries; serialization; every scoring threshold; result disclaimers; logout with an open questionnaire; and the setup screen.

Final checks: `flutter analyze` reports no issues; all 33 tests pass. `flutter run -d emulator-5554 --debug --no-resident` built the x64 debug APK, installed it, and launched successfully on the Android 16 emulator. The unconfigured setup screen is the expected runtime behavior until Firebase is configured. Live Firebase and security-rule execution are not claimed.

The initial all-architecture APK build was stopped while downloading additional Android artifacts; the emulator-specific build completed. An ARM/release build was not verified. Native build output includes upstream Firebase plugin Kotlin Gradle compatibility warnings and a Firestore Java unchecked-operations note; no app analyzer warnings remain. Android SDK Platform 34 was installed by the build tools as a plugin prerequisite.

## Created files

- lib/firebase_options.dart
- lib/data/screening_questions.dart
- lib/models/model_dates.dart
- lib/models/screening_question.dart
- lib/models/screening_session.dart
- lib/services/firestore_service.dart
- lib/services/screening_service.dart
- lib/services/service_error.dart
- lib/screens/auth/password_reset_dialog.dart
- lib/screens/screening/questionnaire_screen.dart
- lib/screens/screening/screening_navigation.dart
- lib/screens/screening/screening_result_screen.dart
- lib/screens/screening/screening_history.dart
- lib/widgets/data_status.dart
- lib/widgets/screening_summary.dart
- test/fakes.dart
- test/screening_service_test.dart
- test/phase_two_widget_test.dart
- FIRESTORE_RULES.md
- PHASE_2.md

## Modified files

- lib/main.dart
- lib/app.dart
- lib/models/child_profile.dart
- lib/services/auth_service.dart
- lib/state/app_state.dart
- lib/screens/auth/auth_screen.dart
- lib/screens/child_registration/child_registration_screen.dart
- lib/screens/home/home_screen.dart
- lib/screens/navigation/app_shell.dart
- lib/screens/screening/screening_screen.dart
- lib/screens/progress/progress_screen.dart
- lib/screens/settings/settings_screen.dart
- test/widget_test.dart
- test/app_state_test.dart
- pubspec.yaml
- pubspec.lock
- android/app/src/main/AndroidManifest.xml (Internet permission for all build modes)
- Generated by Flutter: windows/flutter/generated_plugin_registrant.cc, windows/flutter/generated_plugins.cmake, macos/Flutter/GeneratedPluginRegistrant.swift

Android Gradle configuration was not removed or rewritten. Packages added: firebase_core 4.14.0, firebase_auth 6.6.1, cloud_firestore 6.9.0. Flutter also updates ignored build/plugin metadata. This machine lacked symbolic-link privileges; local junctions in the ignored Windows ephemeral plugin directory allowed package resolution without changing Windows settings. On another Windows checkout, enable Developer Mode if Flutter requests symlink support.

## Phase 3 / later

Clinically reviewed questions/scoring, reviewed TFLite implementation behind the interface, secure photo upload, profile editing/deletion and matching rules, full Urdu localization, exercises/charts, server-side validation, pagination, concurrent-session conflict handling, and production privacy/security review. Facial scanning, Maps/Places, notifications, and PDF remain separately scoped work.
