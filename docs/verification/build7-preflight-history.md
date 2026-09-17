# Build 7 preflight — activation blocked

Date: 2026-09-15. This is an integration preflight, not a verified Build 7 release.
The application version remains 0.9.0+6. Do not distribute the native test harness
or create the final named client-review APK from this incomplete integration.

## Supplied artifacts

Original files were found directly in `C:/Users/muhammadhammad/Downloads` and
copied byte-for-byte to `assets/models/ml/`. Each is 117,488 bytes. No pickle
files were loaded, converted or substituted. No model version was invented.

| Domain/file | SHA-256 |
|---|---|
| `social_xgboost.tflite` | `251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f` |
| `speech_xgboost.tflite` | `734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321` |
| `cognitive_xgboost.tflite` | `fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124` |
| `motor_xgboost.tflite` | `63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312` |

These hashes identify artifacts only, not clinical validation or a provider's
official model version. Client-reported static signature: `serving_default`,
input `questionnaire_input`, output `probabilities`.

## Encoding and compatibility gate

The client confirms feature order Q1–Q10 followed by raw risk_score (0–10), for
`autisense_screening_10x4_v1`. No demographic, photo or facial features are used.
Standard items count No as one risk point; reverse items count Yes as one.
Reverse item numbers: Social 9; Speech 4,7,10; Cognitive 4,5,10;
Motor 1,3,5,7,9. Boundaries remain 0–2 Low, 3–5 Mild, 6–7 Moderate, 8–10 Severe.

The numeric training encoding of Q1–Q10 has **not** been supplied. The project,
Downloads/Desktop, extracted attachments and relevant Documents filenames were
checked for training code/metadata. `Downloads/AutiSense.rar` contains only a
video. Old `.pkl` files were deliberately not opened. The former handoff in this
repository is a required contract, not evidence of how these new models trained.

`tool/domain_model_probe.dart` and
`integration_test/domain_model_compatibility_test.dart` form an isolated probe,
not an application adapter. It checks native interpreter creation, exact single
FLOAT32 [1,11] input/[1,4] output, file hashes, all 1,024 combinations per domain
under **both explicitly labelled encoding hypotheses**, repeated inference,
finite probabilities in [0,1], sum within 0.001 of one, and unique argmax.
It searches every class permutation rather than assuming index order. Every
disagreement is retained with synthetic answers, features, risk and output.
All interpreter instances close in finally blocks. No real child data is used.

Even perfect agreement under both hypotheses cannot establish which encoding
was used during training. No probabilities are softmaxed again. No confidence
or diagnostic probability is exposed to parents. Native probe results are
recorded below.

## Delete Child — explicit architectural stop

Current rules deny deletion of children, sessions, ML results, intervention
cycles/days, assessments and notification preferences. Exercise content is
administrator-written. There is no callable backend or recursive deletion
worker in the repository. `FirestoreService` exposes no deletion operation.

Actual owned subtree:

```text
parents/{parentId}/children/{childId}
  screening_sessions/{sessionId}/ml_results/{resultId}
  exercise_content/{contentId}
  exercise_cycles/{cycleId}/days/{dayId}
  assessments/{cycleId}
  notification_preferences/{preferenceId}
```

Progress is derived from cycles, days and assessments, not a separate current
progress collection. Local profile photos are managed by `LocalChildPhotos`.

Deleting a Firestore document does not delete its descendants; see the
[official deletion guidance](https://firebase.google.com/docs/firestore/solutions/delete-collections).
A client-only loop over known collections cannot guarantee complete cleanup,
including orphan subcollections or concurrent writes. Deleting the child first
also removes the ownership document needed to access descendants under current
rules. Weakening those rules is not a solution.

Per the user's stop instruction, no Delete button or partial deletion path was
added. No live account/child was deleted. A complete implementation requires an
authenticated, owner-checked backend deletion job with a write-blocking deletion
state, recursive descendant cleanup (including orphan descendants), idempotent
retry/status handling, parent/other-child isolation tests, and local photo
cleanup after confirmed completion. Its backend/rules rollout must be agreed
before exposing Delete. This is an architectural requirement, not a request for
credentials.

## Product status while blocked

ML activation, four-domain result persistence, model-result UI/PDF wording and
Edit/Delete UI are not implemented in this preflight. Existing ML configuration
remains disabled; the legacy single-model adapter is still unavailable and is
not used to run these new artifacts. No real-model result is persisted.
Historical rule-based records and reports are unchanged and never relabelled as
ML results. Existing any-Severe referral routing, assessment safeguards, current
photo controls, Maps, startup, Firebase IDs and localization are unchanged.

Facial/DL ASD inference remains disabled. Profile photos are identification only.
There is no image model or 50/50 fusion. This records the current implementation
decision without rewriting historical SRS material. AutiSense is a screening and
support tool; no clinical validation or diagnosis is claimed.

## Verification commands

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
flutter test test/client_review_build_test.dart --dart-define-from-file=config/client-review.json
flutter test integration_test/domain_model_compatibility_test.dart -d emulator-5554 --no-uninstall --dart-define-from-file=config/client-review.json
$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8085'
node --test --test-concurrency=1 tests/firestore/rules.test.mjs
```

The local Firestore emulator uses `demo-autism-care-rules`. No live rules or data
were changed. Windows plugin symlink support required the existing generated
plugin-junction workaround before `flutter pub get` succeeded; no SDK or source
dependency was upgraded.

## Test-runner side effect

The first successful native probe invocation omitted `--no-uninstall`. This
installed Flutter SDK defaults to uninstalling the integration application on
completion. That removed the emulator app package and its private local data,
including any prior local session/photos/cache. This was an unintended testing
side effect, not a child-deletion implementation. No Firebase call was made by
the probe and no persisted cloud records were deleted. Local-only data cannot
be claimed recovered. Subsequent native runs explicitly use `--no-uninstall`.
The normal app is restored after QA; sign-in is required again on this emulator.

## Confirmed native compatibility results

All four interpreters created successfully with exactly one FLOAT32 [1,11]
input and one FLOAT32 [1,4] output. Each candidate encoding was exercised over
1,024 combinations twice per model: **16,384 native inference calls total**.

| Domain | Yes=1 / No=0 | Yes=0 / No=1 | Empirical class-index order |
|---|---:|---:|---|
| Social | 1024/1024 | 1024/1024 | Low, Mild, Moderate, Severe |
| Speech | 1024/1024 | 1024/1024 | Low, Mild, Moderate, Severe |
| Cognitive | 1024/1024 | 1024/1024 | Low, Mild, Moderate, Severe |
| Motor | 1024/1024 | 1024/1024 | Low, Mild, Moderate, Severe |

No mismatches, invalid probabilities or ambiguous argmax occurred. Repeated
outputs were identical. Interpreter closure was verified. This proves project
rubric compatibility for those finite input sets, not training encoding,
clinical validity, predictive accuracy on real children, or calibration.

The exact synthetic boundary vectors, tensor names, timings and empty mismatch
lists are recorded in `docs/verification/build7-domain-model-compatibility.json`.
Training answer encoding still needs developer confirmation, precisely because
both hypotheses pass. There is no basis to label either as the training encoding.

The full Flutter suite passed **358 tests**, including the 12 new asset/preflight
tests and existing Severe override/history/safeguard regressions. The review
configuration test passed **1**. The local Firestore suite passed **48**. Maps
JavaScript passed **4**. The native model probe passed **4** domain tests.
Analyzer: no issues. Existing native profile/UI fixtures passed **4** (normal,
dark, large text and Urdu), and native Maps failure/fallback tests passed **2**.
Total native tests executed successfully: **10** across those three test files.
The older development-only `phase_four_flow_test.dart` was not rerun; assessment
and cycle regression coverage in the full Flutter suite remains passing.
Representative fixture screenshots were also visually inspected. These fixtures
do not validate the deferred new model-result/Edit/Delete flows.

Additional commands executed:

```powershell
flutter test --concurrency=2
node --test test/referral_map_bridge_test.cjs
flutter test integration_test/client_feedback_native_test.dart -d emulator-5554 --no-uninstall --dart-define=AUTISENSE_RUN_PROFILE_QA=true --dart-define-from-file=config/client-review.json
flutter test integration_test/referral_native_failure_test.dart -d emulator-5554 --no-uninstall --dart-define=AUTISENSE_RUN_MAPS_NETWORK_QA=true --dart-define-from-file=config/client-review.json
flutter build apk --debug --dart-define-from-file=.env.maps-demo.json --dart-define-from-file=config/client-review.json
```

The key file was passed by filename only; its contents were not printed or
copied into source/documentation. The normal debug build is for local smoke
testing, not a final named Build 7 artifact.

## Files changed

- Four supplied binaries in `assets/models/ml/`, plus their asset-directory
  entry in `pubspec.yaml`.
- `tool/domain_model_probe.dart`, `test/domain_model_probe_test.dart`,
  `integration_test/domain_model_compatibility_test.dart`.
- `docs/verification/build7-domain-model-compatibility.json` (synthetic native
  evidence only; no real account/health data).
- This document, `AI_MODEL_READINESS.md`, `DOMAIN_MODEL_HANDOFF.md`, and
  `CLIENT_REVIEW_HANDOFF.md`.

No application Dart code, Firebase identifiers/rules, product flags or model
activation configuration was changed. No final named/desktop APK was produced.

## Exact outstanding decisions/work

1. Obtain the training developer's explicit numeric Yes/No encoding or the
   training/preprocessing script. Both binary hypotheses match, so runtime
   agreement alone cannot answer this. Official model version and training
   provenance remain unspecified; continue identifying binaries by hash.
2. Agree/provide the trusted deletion backend described above before implementing
   Delete Child. Existing rules must not be weakened to permit partial cleanup.
3. Resume the four-domain runtime adapter, bounded inference/failure handling,
   immutable per-domain provenance persistence/security changes, successful-model
   result/PDF presentation, and profile editing/deletion. These are not claimed
   implemented by this preflight.
4. Run the remaining new-feature end-to-end QA with a disposable test child and
   repeat authenticated historical-data restoration after emulator sign-in.
   Do not create the final named client-review APK before all integration gates
   pass. No real-child screening or deletion was performed in this preflight.

## Normal Android app restored

The normal `lib/main.dart` debug APK built successfully, installed with `adb
install -r`, and launched on emulator-5554. Manifest remains versionName 0.9.0,
versionCode 6. Onboarding was visually verified with no test harness/debug banner.
Firebase initialized in 2,017 ms, auth reported signed out in 52 ms, preferences
restored in 69 ms. Authenticated history restoration/new screening/deletion/PDF
end-to-end checks remain incomplete; this launch is not a claim of that QA.
The previous Desktop Build 6 APK was not modified. No final named APK was built.
