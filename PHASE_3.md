# Phase 3 implementation and verification

## Delivered scope

The existing Flutter project, Firebase Auth initialization, parent/child paths, navigation and screening history are preserved. Questionnaire completion now saves all 40 answers independently of AI availability. New default sessions finish with `classifierVersion: unscored-v1` and null score/severity. Legacy `development-v1` results remain readable with their original disclaimer.

An asynchronous questionnaire classifier interface, strict metadata loader, explicit feature encoder and on-device TFLite adapter are implemented. Real inference activates only after a supplied compatible model and explicit enabled configuration pass validation. Missing/disabled models show **“Questionnaire AI model is not available in this build.”** Malformed metadata and inference failures show controlled errors. An explicit `ALLOW_DEVELOPMENT_ML` build flag permits the inherited development classifier; default builds do not fabricate AI scores.

Questionnaire result screens show child name, severity label/meter, model name/version, timestamp, confidence interpretation, development banner where relevant, and the clinical disclaimer. Loading, analysis, saving, unavailable, failure, retry and success states are distinct. Duplicate inference submissions share an operation. Save retries preserve the inferred result instead of generating another timestamp/score. Logout/disposal prevents late inference results from initiating persistence.

Facial screening is intentionally unavailable because autism predictions from facial appearance infer sensitive health information from biometric appearance. The implemented screen collects no photo and allows Skip or Return Home. Skip opens a questionnaire-only summary, explicitly explaining that no facial or 70%/30% combined score was generated. No camera/gallery packages, camera/storage permissions, image uploads, facial model, image preprocessing, or fabricated face-detection indicator were added. Facial/combined persistence remains denied. This portion of the requested Phase 3 is not implemented as specified.

## Architecture and source inventory

New files:

- `lib/ai/app_ai_config.dart`: production-safe flag and asset paths.
- `lib/ai/models/ai_errors.dart`, `ai_model_metadata.dart`, `ml_screening_result.dart`: controlled errors, explicit contract and Firestore serialization.
- `lib/ai/classifiers/screening_classifier.dart`, `development_screening_classifier.dart`, `tflite_screening_classifier.dart`: asynchronous API, clearly tagged development adapter, real native-inference adapter.
- `lib/ai/preprocessing/questionnaire_preprocessor.dart`: feature order, version/text validation and explicit binary encoding.
- `lib/ai/services/model_loader.dart`, `ai_inference_service.dart`, `ml_result_controller.dart`: asset detection, inference coalescing, bounded UI state and persistence orchestration.
- `lib/screens/screening/ml_result_screen.dart`, `lib/screens/facial_scan/facial_scan_screen.dart`, `lib/screens/combined_result/combined_result_screen.dart`: questionnaire result and safe unavailable/skip screens.
- `lib/widgets/severity_meter.dart`: wraps for narrow displays; identifies questionnaire severity rather than a combined score.
- `assets/models/model_config.json`, `assets/models/README.md`: disabled known-empty metadata and expected asset location; no fake binary.
- `test/phase_three_ai_test.dart`, `test/phase_three_widget_test.dart`: Phase 3 coverage.
- `AI_MODEL_REQUIREMENTS.md`, `PHASE_3.md`: model contract, limitations and implementation record.

Modified files:

- `pubspec.yaml`, `pubspec.lock`: `tflite_flutter 0.12.1` and model asset directory; Flutter-generated plugin registration reflects the dependency.
- `lib/services/screening_service.dart`, `lib/models/screening_session.dart`: completion without scoring, legacy compatibility and explicit development test opt-in.
- `lib/state/app_state.dart`: injectable AI service; normal questionnaire service no longer scores by default.
- `lib/services/firestore_service.dart`: owned result server read and idempotent result write.
- `lib/screens/screening/screening_result_screen.dart`, `screening_history.dart`, `lib/widgets/screening_summary.dart`: new result route and meaningful unscored history text; original development result UI retained.
- `lib/screens/screening/screening_screen.dart`: availability-aware wording instead of claiming placeholder scoring always runs.
- `android/build.gradle.kts`: scope Kotlin JVM target 11 to `tflite_flutter`, matching that plugin's declared Java 11 target. This fixes a Java 11/Kotlin 25 mismatch with the installed JDK; it does not disable compiler validation or change Firebase dependencies.
- `test/fakes.dart`: result repository fake and explicit legacy-scoring regression fixture.
- `firestore.rules`, `FIRESTORE_RULES.md`, `tests/firestore/rules.test.mjs`: unscored completion and owned immutable ML-result schema/tests.

## Firestore

New result path:

`parents/{parentId}/children/{childId}/screening_sessions/{sessionId}/ml_results/questionnaire`

ML results require a completed matching session under an existing owned child. Payload IDs, questionnaire version, label, metadata, confidence and development status are validated. Unknown/photo fields are rejected. Only the owner can read/list/create; updates must be byte-equivalent document data; deletes remain denied. Existing parent/child/session ownership and completed-session immutability are retained. No top-level AI collection is introduced.

Production rules do not prove that client-generated inference is genuine, calibrated or medically valid. No photo bytes or image identifiers are stored.

Deployment command (only after tests and live-project review):

```powershell
firebase deploy --only firestore:rules --project autism-care-app-a7c34
```

Published to `autism-care-app-a7c34` after all 26 security tests passed and the live project was confirmed unchanged since the prior verified deployment. Live Rules API readback exactly matched local `firestore.rules`. Release ruleset: `453c0db0-8252-4b46-b5ce-79076c1d957d`.

## Tests and device validation

Final results (September 9, 2026):

| Check | Result |
| --- | --- |
| flutter pub get | Passed |
| flutter analyze | No issues |
| flutter test | All 65 tests passed |
| Firestore emulator security tests | All 26 tests passed |
| Android debug APK | Built successfully |
| Android emulator | APK installed over existing app; launch restored signed-in account, loaded the existing child and opened screening/history without authorization errors |
| Production data during verification | No test account, child, screening answers or AI result was created; existing records were only viewed |
| Questionnaire completion | All 40 answers completed through widget UI with default safe configuration; saved unscored completion, unavailable AI state, no result write |
| Live rules | Deployed after tests; exact content equality verified through Rules API |
| Actual native model inference | Not verified: no model binaries/metadata supplied |
| iOS | Not built or run on Windows |

```powershell
flutter pub get
flutter analyze
flutter test
npm ci --prefix tests/firestore
firebase emulators:exec --only firestore --project demo-autism-care-rules "npm --prefix tests/firestore test"
flutter build apk --debug
flutter run -d emulator-5554 --debug --no-dds --no-resident
```

Tests cover inherited development thresholds, explicit fallback behavior, valid-classifier precedence, metadata/feature encoding, malformed/missing assets, output validation, serialization, duplicate inference, timeouts/logout, saved-result reload, save retry, result UI, unavailable/skip UI, narrow screens, and default 40-answer completion. Existing login, child creation, screening resume/Back/retry and history regression tests remain included. Rules tests run against the real local rules evaluator, with a demo project and no production test data.

This Windows environment lacked permission to create a new symbolic link during package resolution. A junction was added only at the generated project-local `windows/flutter/ephemeral/.plugin_symlinks/tflite_flutter` path; `flutter pub get` then succeeded. No global machine setting was changed.

iOS source remains compatible with the mobile package API. No new camera/photo permissions are needed because no images are collected. Building and running iOS requires macOS + Xcode, CocoaPods as required by the package, and device verification; no iOS build/runtime verification is claimed here.

## Remaining prerequisites and next scope

Read `AI_MODEL_REQUIREMENTS.md` for the exact binary, feature order, question texts, encoding, labels, version, confidence semantics, test vectors and validation evidence required from the model owner. There is no active real ML inference and no real DL inference. This is not a production-validated AI release.

No development 70/30 mapping or medical threshold was invented. Any future combination needs an appropriate non-image evidence source and approved numeric mapping/calibration first.

Recommended Phase 4 scope, separately implemented and tested: intervention video content, post-cycle assessments, progress charts based on comparable versioned records, specialist finder, opt-in notifications, and consent-aware PDF export. Keep these features independent of unvalidated AI outputs and preserve the ownership/privacy controls.
