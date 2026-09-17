# Final backend and screening integrity audit

Date: 2026-09-09. Project: `autism-care-app-a7c34`.

## Changes and validation

No application code, startup behavior, UI, questionnaire content, or Firestore rules were changed. Added 54 Flutter integrity checks in `test/screening_integrity_audit_test.dart` and eight security tests in `tests/firestore/rules.test.mjs`.

- `flutter analyze`: no issues.
- `flutter test`: 207 passed.
- Firestore emulator security suite: 48 passed, zero failures/skips, using isolated project `demo-autism-care-rules`.
- `flutter build apk --debug`: successful. APK: `build/app/outputs/flutter-apk/app-debug.apk`.

## Live rules and ownership

Read the default live Firestore release before and after security testing. Both readbacks exactly match local `firestore.rules`; deployment was neither required nor performed.

- Live ruleset: `17fb34cc-1a27-4170-869a-90c23eaee93f`.
- Local SHA-256: `005e6d056a483d564eadd4e03e08838f96de9dd0029ee25293f7526d6fc2ec0f`.
- Readbacks: `.dart_tool/phase5-live-integrity-before.json` and `.dart_tool/phase5-live-integrity-after.json`.
- Security log: `.dart_tool/integrity-rules-tests.log`.

Tests check ownership in both directions (Parent A versus Parent B), including document reads, collection queries, creates/replacements, updates and deletes. Covered actual paths:

- `parents/{parentId}`
- `parents/{parentId}/children/{childId}`
- Child `screening_sessions/{sessionId}`, including embedded questionnaire answers
- Session `ml_results/{resultId}`
- Child `exercise_cycles/{cycleId}` and cycle `days/{dayId}`
- Child `assessments/{assessmentId}`

Progress is derived from owned cycle/day/assessment data; questionnaire responses are embedded in sessions. There is no separately writable questionnaire/progress/result collection. Tests explicitly deny undeclared equivalents. Existing tests also cover notification preferences, content access, schema checks, incomplete/immutable results and unauthenticated access. No global authenticated-user access or unconditional allow was introduced.

Boundary: security rules enforce ownership, supported session structure, answer numbering/count, version locking and completed-record immutability. They do not recompute the screening rubric or validate every nested answer value/text against an authoritative server questionnaire. Runtime rubric validation and tests cover the current application contract; this audit does not claim server-side scoring attestation against a modified client.

## Questionnaire and scoring

Current version: `autisense_screening_10x4_v1`. Exactly 40 questions, ordered Social, Speech, Cognitive, Motor, with 10 each. Stable IDs use the domain name and two-digit within-domain number (for example `social_01`); global question numbers are 1–40. Existing fixture tests verify exact content, stable IDs, ordering and reverse flags.

Reverse-scored items, individually tested with both responses:

- Social: 9
- Speech: 4, 7, 10
- Cognitive: 4, 5, 10
- Motor: 1, 3, 5, 7, 9

For every domain, explicit tests verify 0/2 Low, 3/5 Mild, 6/7 Moderate and 8/10 Severe (32 boundary cases). Four isolated Severe-domain scenarios each navigate to the actual Referral screen through both the direct action and the AI-availability return path (eight widget scenarios). No average or unavailable-ML fallback downgrades referral.

Searched active `lib` and model assets for 15-per-domain, 60-question, `/15`, `/60` and 70/30 assumptions: no obsolete current-version behavior found; nothing removed. Historical-version compatibility remains intact.

## Session and account integrity

Regression coverage verifies autosave/resume, write failure and retry, stable session IDs, question-version locking, historical completed-record immutability, child isolation, and duplicate submission protection. New tests explicitly verify 39/40 cannot complete, 40/40 completes once, a repeated completion cannot mutate the result, and changing children during an in-flight autosave cannot insert another child's answers into the active session.

Logout delegates to Firebase Auth and clears local state/subscriptions without deleting Firestore documents. Existing persistence tests verify retained child records. The real signed-in account was not intentionally logged out, cleared or deleted. Application debug logging was inspected: startup timings/status/error codes do not log UID, email or raw health answers.

## Client-facing language

Current result UI and PDF identify screening and the project screening rubric, show domain indicators/severity, and include non-diagnostic limitations. The rubric is not represented as clinically validated or as a trained ML diagnosis. Previous-diagnosis history fields and historical-version disclaimers are legitimate context and were retained.

## Android smoke test

Installed the newly built debug APK with `adb install -r` (Success), preserving app data, then force-stopped and launched it on `emulator-5554`. Visually verified Home with the existing signed-in parent and child, then Progress with persisted screening history. Returned to Home. No startup timeout, permission-denied error, fatal exception or overflow was observed during this smoke test. No new production screening was submitted.

Observed debug timings: Firebase initialization 12,173 ms; Auth restoration 216 ms; parent load 9,611 ms; child load 4,475 ms (initial cached snapshot); history load 1,333 ms. These establish successful session/data restoration on this launch, not a guarantee of uncached network latency. Logs: `.dart_tool/integrity-android.log`. Screenshots: `.dart_tool/integrity-home.png` and `.dart_tool/integrity-progress.png`.

No blocker was found for the requested client-review audit. Native logout was deliberately not performed; its non-deletion behavior was checked through code and regression coverage. Cross-parent security checks ran against the Firestore emulator using the exact live rules, not against real parents' production data.
