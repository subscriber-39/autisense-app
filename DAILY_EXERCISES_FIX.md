# Daily Exercises patch — 2026-11-16

## Reproduced defect

The delivered Build 8 Final APK reproduced the phone report on emulator-5554:
Daily Exercises → Start 15-day cycle → “Change not confirmed” / “Exercise content
is not installed.” Evidence: local `build/qa/exercise-bug-before.png`.

`ExerciseScreen` exposed Start unconditionally whenever no saved cycle existed.
`FirebaseSupportRepository.start()` in
`lib/support/services/support_repository.dart` selects
`FirestoreExerciseContentService` in client review. Its `schedule()` method in
`lib/support/services/exercise_content_service.dart` reads
`parents/{parentId}/children/{childId}/exercise_content/phase-1` using
`Source.server`. A missing document throws the exact reported StateError.
This document is a 15-day program configuration, not the installed activity
catalog. `SupportController.action()` forwards that message; the displayed Retry
called `SupportController.load()`, which reloads saved cycles/assessments/settings,
not the missing program configuration. Starting again therefore failed again.

Meanwhile `ClientActivityLibrary` independently loaded
`assets/exercises/catalog.json`. Its 40 entries and 18 physical MP4s were already
bundled, including 10 Motor text-only and six supplied Speech guidance activities.
Installed activities were incorrectly conflated with a missing scheduled program.

## Resolution

- `ClientActivityCatalog` is the single local loader/validator shared by Daily
  Exercises and Activity Library. It checks 40 unique question mappings and
  installed video references against the runtime asset manifest. It makes no
  Firestore/network request and has bounded local loading.
- `OfflineActivityEntry` verifies that catalog before exposing the library. A
  genuine catalog/media failure has a Retry action that reloads that resource.
- Activity Library also has a real local-content Retry, with one retained loading
  future instead of reloading during every build.
- Client-review Daily Exercises explains that a reviewed day-by-day schedule has
  not been supplied. The unavailable new-program Start action is omitted.
  Development-only placeholder schedules remain guarded by the existing explicit
  non-review development flag.
- An old missing-schedule error is not presented as missing installed activities.
  Saved-program network failures remain visible without blocking local browsing.
- Saved historical cycles, day assignments, completions, assessments, local
  child-specific participation, scoring, models, PDFs and Firebase rules remain
  on their existing paths. No schedule was seeded, no approval flag changed, and
  no clinical progression policy was activated.

## Exact schedule dependency

The supplied material is an activity library, not an approved 15-day assignment
plan. No reviewed day-by-day plan/version was supplied in the client documents or
bundled reviewed configuration. The affected account's required phase document
is absent, as demonstrated by the reproduced server-backed Start failure.

A new scheduled program still requires an explicitly reviewed plan identifying
which existing catalog activity IDs belong to each day/phase, any approved
durations/adaptations, its version and review/approval record, and a corresponding
reviewed schedule adapter/configuration. The current legacy Firestore schedule
contract expects approved=true, a non-empty version, and days 1–15 containing
2–4 valid non-development ExerciseItems per day. Its legacy videoUrl contract is
HTTPS; it is not a declaration that the new offline library is scheduled.
Future program integration must resolve that mapping explicitly rather than
copying/inventing activity content or pretending existing approval.

The patch deliberately does **not** claim that a new 15-day cycle, Day 1 or all
15 days were started or clinically approved. Existing-cycle regression tests
exercise preservation of legacy mechanics only.

## Patch identification

Source version: 0.9.0+9 (build number incremented to distinguish the fix).
Delivery name: `AutiSense-v0.9.0-Build8-Exercise-Fix.apk`.
Previous Build 8 Final APK is preserved. Test and exact artifact results are
recorded under `docs/verification/exercise-fix-*.json` after verification.
Android emulator QA does not substitute for testing the reporting physical phone.

## Verified patch result

Analyzer clean; 450 Flutter tests (including six new regression cases), four
Android tests and 61 Firestore security tests passed. The existing-child and
newly registered child Android cases use isolated fixtures; no live child was
created. Delivered APK bug reproduced before the fix. Exact fixed APK tested
online and after offline cold restart: library opens, no obsolete missing-content
error/unapproved Start action, local video play/pause works, and Declined/Uncertain
participation survives force-stop/restart and appears in Progress.

New 15-day cycle / Day 1 / all 15 days: **not enabled or claimed** because no
approved day-by-day plan was supplied. Existing-cycle mechanics remain covered
by the unchanged regression tests. No physical phone was connected for this run.

Artifact: C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build8-Exercise-Fix.apk

Bytes: 498481673; SHA-256: ca1629a2a1c0a701d35670e0a5c27f85656bf37be13dc0b764640e50840b6071.
Valid existing client-review/debug signature; generated, project, Desktop and
installed file hashes match. Old Build 8 Final APK hash remains unchanged.

Changed files:
- `lib/support/screens/exercise_screen.dart`
- `lib/support/screens/client_activity_library.dart`
- `lib/support/services/client_activity_catalog.dart`
- `lib/support/widgets/offline_activity_entry.dart`
- `pubspec.yaml`
- `test/daily_exercises_content_test.dart`
- `integration_test/daily_exercises_offline_test.dart`
- `DAILY_EXERCISES_FIX.md`
- `CLIENT_REVIEW_HANDOFF.md`
- `docs/verification/exercise-fix-artifact.json`
- `docs/verification/exercise-fix-qa.json`
