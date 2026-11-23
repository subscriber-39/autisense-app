# Parent-selected 15-day planner and guarded child deletion

Delivery source: 0.9.0+11, continuing the verified formatting build 0.9.0+10.
Date: 2026-11-17 (America/Chicago).

## Planner

The bundled catalog contains 40 activities and 18 offline videos, but no approved
15-day assignment schedule. The Firestore schedule adapter still requires an
administrator-approved per-child catalog. Development demo assignments are not
approved schedules. Existing historical server cycles remain readable and unchanged.

The new planner is explicitly parent-selected, not a prescribed treatment program.
All 15 days are accessible immediately. Parents choose/change any of the existing
activities for each day; no clinical activity assignment, dose, severity outcome,
assessment threshold or automatic phase progression is introduced. Rest days,
declining and stopping are permitted. Finishing a day does not require participation.

The Daily Exercises card starts/resumes the local routine. A completed routine can
be followed by another; earlier cycle files/participation are retained. The current
day, choices and finished-day set are atomically saved to a parent+child hashed
private file. Participation uses the existing player/instruction/detail UI, with
an additional cycle/day owner namespace. Earlier library participation is untouched.
Each day shows its saved participation, comfort and optional notes.

This data is device-local. There is no application cross-device synchronization,
server backup or merge for this new planner. Uninstall/data clearing can remove it.
Original activities, source documents, videos, screening, inference and PDFs are
unchanged. The unreviewed *prescribed* 15-day program remains unavailable; the
self-directed routine replaces the old parent-facing missing-schedule notice.

## Secure deletion: implemented, NOT deployed or active in the delivery APK

- Home has a guarded Lucide trash action beside Edit Child. It is compiled off by
  default and explicitly false in config/client-review.json. No fake action is shown.
- The dialog requires Cancel/Delete Child plus an explicit permanent-deletion
  checkbox; no one-tap deletion. Large names/content scroll.
- deleteChild is an authenticated Firebase callable, with server-side enablement
  also false unless CHILD_DELETION_ENABLED=true is explicitly configured.
- The backend derives the parent path from request.auth.uid, accepts only a child
  ID and explicit confirmation, and validates persisted child ID/parent ownership.
- It creates a server-only deletion journal/tombstone outside the child subtree.
  Paired rules reject child recreation/updates and all descendant writes once this
  exists. Clients cannot create, modify or remove the tombstone.
- Recursive deletion covers every collection under exactly the owned child,
  including screening_sessions/ml_results, exercise_cycles/days, assessments,
  progress and any future descendants. It preserves other children, parents and
  the authentication account. The root is removed only after descendants finish.
- Partial failures throw an unconfirmed result. The tombstone remains locked and
  retry is idempotent, including after a response is lost. No false success.
- There is no Firebase Storage/cloud-media integration in this project. Child
  photos are device-local. No arbitrary bucket paths or unrelated cloud objects
  are deleted. A future cloud-media feature needs a reviewed ownership manifest.
- Client cleanup happens only after confirmed server completion, checks the signed-in
  owner, and removes this child's local planner, library/day participation and photo.
  A private atomic retry journal survives process death/uncertain network results;
  authenticated restore retries pending work without blocking startup. Other
  devices' local copies are not remotely wiped by this implementation.
- The existing last-child Home empty state and registration action remain in use.

The production project has NOT been accessed to test deletion. No rules/functions
have been deployed, no real child was deleted, and no Git commit/push was performed.

## Deployment gate (commands documented only; NOT executed)

Requires explicit approval, review of the paired rules/functions, production runtime
and billing/service-account permissions, then controlled post-deployment testing.
The emulator used host Node 24; package.json targets Node 22. Production Node 22
verification remains a deployment gate. Do not enable only the client flag or only
the function without the paired tombstone rules.

After approval, configure CHILD_DELETION_ENABLED=true in the server deployment
configuration, then deploy the reviewed paired changes:

```powershell
firebase deploy --only firestore:rules,functions:autisense-trusted --project autism-care-app-a7c34 --non-interactive
```

Read back deployed rules, verify the callable and ownership/retry behavior using
approved disposable accounts, then create a separate build explicitly enabling
AUTISENSE_CHILD_DELETION_ENABLED. The current delivery keeps it false.

## Repeatable local verification

Use only the demo project and synthetic records. The ignored functions/.env.local
sets CHILD_DELETION_ENABLED=true only for emulator QA.

```powershell
Set-Content -Encoding ascii functions/.env.local 'CHILD_DELETION_ENABLED=true'
firebase emulators:start --only firestore,auth,functions --project demo-autism-care-rules --non-interactive
$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8085'
$env:GCLOUD_PROJECT='demo-autism-care-rules'
npm ci --prefix functions
npm test --prefix functions
npm test --prefix tests/firestore
flutter analyze
flutter test
```

Run backend and rules suites SEQUENTIALLY: both deliberately reset the synthetic
emulator database. Never point these tests at a real project.

Android tests: integration_test/parent_planner_native_test.dart (main flow and six
responsive cases), client_activity_ui_test.dart (video/participation), and
 daily_exercises_offline_test.dart (existing/new-child missing server schedule).
Always pass --no-uninstall to flutter test on Android to preserve device-local
state. A second process with PLANNER_RESTART_CHECK=true verifies the synthetic saved
routine after force-stop while Wi-Fi/mobile data are disabled.

Implementation references: [Firebase callable functions](https://firebase.google.com/docs/functions/callable)
and [Firestore deletion](https://firebase.google.com/docs/firestore/manage-data/delete-data).
Final counts, APK hashes and installation evidence are recorded in
`docs/verification/planner-deletion-*.json` after QA completes.

## Final delivery evidence

- Analyzer: no issues. Flutter: 472 passed.
- Firestore security: 62 passed. Trusted backend emulator: 9 passed.
- Android: 12 unique cases, 13 successful executions across three final runs
  (7 planner/layout, 2 offline restart/repeated large-text, 4 player/library).
- Final exact named APK: signed-in Home/child restored, Start/Continue routine,
  activity choice, video playback and force-stop/resume verified. Screening landing
  and history still load. No new screening or fabricated participation was saved.
  One local routine with one selected activity was created during manual smoke QA.
- All 40 catalog entries, 18 videos and four ensemble model hashes match source.
- Prior Build 10 APK preserved. No production deletion, deployment or Git push.
- Signature: valid existing debug/client-review signer; generated, project,
  Desktop and pulled installed APK hashes match.
- Emulator only; no physical-device QA performed in this task.

Project APK: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build11-15Day-Planner.apk`

Desktop APK: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build11-15Day-Planner.apk`

Size: 475326400 bytes. Version: 0.9.0+11.

SHA-256: `53f9c5c3403dcbf83bb6e1e66f4992e2dcfd83266780b37faa67aaf3e03e40b9`

## Files for this request

- lib/support/services/parent_activity_planner.dart
- lib/support/screens/parent_activity_planner_screen.dart
- lib/support/screens/exercise_screen.dart
- lib/services/child_deletion_service.dart
- lib/services/child_local_cleanup.dart
- lib/state/app_state.dart
- lib/widgets/delete_child_action.dart
- lib/widgets/cards/child_profile_card.dart
- config/client-review.json, pubspec.yaml
- functions/index.cjs, functions/delete-child.cjs, package.json/package-lock.json,
  functions/test/callable.test.cjs and deletion.test.cjs
- firebase.json, firestore.rules, FIRESTORE_RULES.md
- test/parent_planner_deletion_test.dart, test/child_local_cleanup_test.dart,
  test/daily_exercises_content_test.dart
- integration_test/parent_planner_native_test.dart,
  planner_existing_regressions_native_test.dart, daily_exercises_offline_test.dart
- FIFTEEN_DAY_AND_DELETION_FIX.md, CLIENT_REVIEW_HANDOFF.md,
  docs/verification/planner-deletion-artifact.json and planner-deletion-qa.json

The pre-existing Daily Exercises and formatting changes remain intact.
