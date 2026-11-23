> Build 8 final acceptance (2026-11-11): version 0.9.0+8 uses the four official rebuilt ensemble exports for new screenings. Desktop and Android passed all 1024 inputs/domain with zero difference. Live save/restart/reload and final named APK verification passed. Historical Build 7 records stay unchanged. See [BUILD8_ENSEMBLE_INTEGRATION.md](BUILD8_ENSEMBLE_INTEGRATION.md) and [CLIENT_REVIEW_HANDOFF.md](CLIENT_REVIEW_HANDOFF.md). Build 7 notes below are historical.

> Final packaging update (2026-09-16): the named Build 7 client-review APK has now been created, verified and smoke-tested. See [CLIENT_REVIEW_HANDOFF.md](CLIENT_REVIEW_HANDOFF.md) for the authoritative final paths, SHA-256 and checks. The integration notes below were recorded before final packaging.

# Build 7 status — 2026-09-16

The training encoding gate is resolved from the client conversation: **Yes=1,
No=0; Q1–Q10 raw; reverse-scoring only for risk_score**. The four real supplied
models use FLOAT32 [1,11] -> FLOAT32 [1,4], class order **Low, Mild, Moderate,
Severe**. All 16 authoritative vectors passed at 1e-5 before runtime activation.
Real application inference is enabled for new version-locked 40-answer sessions.
Historical results are not upgraded or relabelled. Facial/DL inference stays off.
No clinical diagnostic accuracy is claimed.

See [BUILD7_ML_INTEGRATION.md](BUILD7_ML_INTEGRATION.md) for artifact hashes,
persistence, test evidence, deployed provenance rules and Edit Child. Live
normal-app verification is recorded in [build7-live-qa.md](docs/verification/build7-live-qa.md). Delete Child is omitted pending the reviewed backend
design in [CHILD_DELETION_DESIGN.md](CHILD_DELETION_DESIGN.md).
Assessment automation and development shortcuts remain disabled in client review.
No final named Build 7 APK has been created. Earlier readiness findings below
are historical and do not describe this resolved model contract.

Automated validation: analyzer clean; 384 Flutter, 53 security, 1 review-config,
4 Maps JavaScript and 19 native tests passed. Working debug version 0.9.0+7
is installed on the emulator; all four bundled model hashes match. Signed-in
QA passed using a separate synthetic child, including two complete screenings,
Edit Child, PDF and cold history restoration. See the dated live QA evidence.
No final named Build 7 APK has been created.

---
## Historical handoff (superseded)

# Current model readiness — 2026-09-15

Four client-supplied `.tflite` files are now imported under `assets/models/ml/`.
They are not activated. The former zero-artifact finding below is historical.
See [BUILD7_ML_INTEGRATION.md](BUILD7_ML_INTEGRATION.md) for SHA-256 provenance,
native compatibility evidence, unconfirmed answer encoding and release blockers.
The candidate domain input is [1,11] FLOAT32 (Q1–Q10 plus approved risk_score),
not the legacy aggregate input or the former proposed [1,10] handoff.
No facial inference, mock model result or confidence claim is enabled.

---
# ML / AI model readiness audit — 2026-09-10

**NOT READY FOR MODEL ACTIVATION.** Zero `.tflite` or `.lite` files were found in the project, including ignored/generated directories (excluding dependency and Git directories). The current client-review build uses the transparent, non-diagnostic **Project screening rubric**. No production model version, feature semantics, class order or accuracy is invented. No APK was rebuilt.

## Domain readiness

| Domain / expected future filename (not supplied) | File supplied | Compatible with 10 questions | Feature contract known | Class order known | Provider vectors supplied | Ready |
| --- | --- | --- | --- | --- | --- | --- |
| Social / social_model.tflite | No | Unknown | No | No | No | No |
| Speech / speech_model.tflite | No | Unknown | No | No | No | No |
| Cognitive / cognitive_model.tflite | No | Unknown | No | No | No | No |
| Motor / motor_model.tflite | No | Unknown | No | No | No | No |

Actual tensor counts, shapes, dtypes and feature counts are unavailable for all four absent models. Extra age, gender, family-history or diagnosis inputs are unknown. Shapes alone would not establish their meaning.

## Exact source/artifact inventory (paths relative to project)

| Paths | Role |
| --- | --- |
| `assets/models/model_config.json`, `assets/models/README.md` | Disabled aggregate configuration and installation guidance; empty versions, labels, shapes and validation vectors |
| `lib/ai/app_ai_config.dart` | Default asset paths and explicit debug fallback flag; configured `assets/models/questionnaire_model.tflite` is absent |
| `lib/ai/models/ai_model_metadata.dart` | Metadata contract, feature/text/encoding validation, ordered labels and provider-vector validation |
| `lib/ai/preprocessing/questionnaire_preprocessor.dart` | Complete-session feature encoding in documented order |
| `lib/ai/classifiers/screening_classifier.dart`, `lib/ai/classifiers/tflite_screening_classifier.dart` | Classifier interface, worker-isolate native adapter, tensor checks and probability parser |
| `lib/ai/services/model_loader.dart`, `lib/ai/models/ai_errors.dart` | Asset/config loading and controlled error types |
| `lib/ai/services/ai_inference_service.dart`, `lib/ai/services/ml_result_controller.dart` | Coalesced inference, loading/saving/unavailable/failure states and bounded UI operations |
| `lib/ai/models/ml_screening_result.dart`, `lib/services/firestore_service.dart` | Result versions, confidence provenance and persistence |
| `lib/ai/classifiers/development_screening_classifier.dart`, `lib/services/screening_service.dart` | Explicit legacy development placeholder; `development-v1`, not a trained model |
| `lib/data/screening_questions.dart`, `lib/models/screening_question.dart`, `lib/models/screening_session.dart`, `lib/services/project_screening_rubric.dart` | Authoritative input/version/session contract and separate deterministic rubric |
| `lib/screens/screening/questionnaire_screen.dart`, `lib/screens/screening/project_rubric_screen.dart`, `lib/screens/screening/ml_result_screen.dart`, `lib/screens/screening/screening_result_screen.dart` | Questionnaire, transparent rubric, ML availability and historical presentation |
| `lib/ai/services/future_fusion_policy.dart`, `lib/screens/facial_scan/facial_scan_screen.dart`, `lib/screens/combined_result/combined_result_screen.dart` | Unavailable facial feature and disabled future combination |
| `pubspec.yaml`, `pubspec.lock` | TFLite dependency and bundled model-directory declaration; no trained weights |
| `test/phase_three_ai_test.dart`, `test/phase_three_widget_test.dart`, `test/ai_model_readiness_test.dart` | Synthetic adapter/metadata fixtures, output parser, error/timeout/UI tests; not provider validation evidence |
| `test/client_reconciliation_test.dart`, `test/screening_integrity_audit_test.dart`, `test/screening_service_test.dart`, `test/fixtures/autisense_questionnaire_v1.json` | Current rubric/version/reverse/Severe safety tests and questionnaire text fixture; not training data |
| `AI_MODEL_REQUIREMENTS.md`, `PHASE_3.md`, `CLIENT_RECONCILIATION_UPDATE.md`, `BACKEND_SCREENING_INTEGRITY_AUDIT.md` | Integration requirements and historical implementation/audit context |

No separate provider label files, production validation vectors, model-training code, datasets or evaluation reports were found.

## Current contract and gaps

`autisense_screening_10x4_v1` has 40 questions, ten per Social/Speech/Cognitive/Motor. The aggregate adapter accepts one float32 input `[1,40]` and one float32 output `[1,4]`. These are **adapter requirements**, not inspected model tensors. It cannot load four domain models or infer extra-feature semantics. No active 15-feature/60-answer assumption was found in `lib/ai`; obsolete contracts are rejected. Historical development fixtures remain historical.

Preprocessing requires a complete version-matched session, exact question texts and feature order, and explicit Yes/No encoding. It encodes raw responses; it does not guess risk/reverse encoding or normalization. A model requiring different preprocessing needs documented implementation before activation.

The existing aggregate label vocabulary is `No ASD Indicators`, `Mild`, `Moderate`, `Severe`; future domain concepts are `Low`, `Mild`, `Moderate`, `Severe`. Equivalence is **not established**. Ordered provider labels and a reviewed domain adapter/schema are required. The parser only accepts probabilities with a unique maximum, finite values in [0,1], and sum within 0.001 of one. It does not apply softmax or guess logits/scores.

Successful ML records preserve `questionnaireVersion`, `modelName`, `modelVersion`, `metadataVersion`, development provenance and confidence interpretation. Inference status is **transient only** (`MLResultStatus`); no explicit persisted status exists. Unavailable/failed attempts create no ML result. Persistent inference-status support is an outstanding activation requirement, not silently claimed complete. No schema/rules changes were needed for today's disabled state.

## Safety and failure handling

- Missing/disabled asset: controlled unavailable screen, retry/return path, no fabricated result or confidence. Questionnaire answers still complete and persist independently.
- Corrupt metadata: configuration error. New early binary identifier check rejects non-TFLite payloads; a `TFL3` header alone does not establish validity. Native interpreter errors remain controlled failures.
- Native tensor count/shape/dtype mismatch: rejected by the same extracted guard used by native inference and unit tests. Wrong class count, NaN/Infinity, invalid probabilities and ambiguous winners: rejected.
- Provider vectors now require input, output, explicit expected class and bounded tolerance. Both predicted class and output values are checked before user inference. Installed vectors remain empty, so integration is **NOT VALIDATED**. Synthetic test vectors are not provider evidence.
- Controller load/inference/save each have a 20-second timeout with visible retry; late completion cannot become a fabricated result. Timeout does not terminate native work; retries join pending inference. A permanently hung native interpreter needs an app restart. Native execution cannot be certified without an actual model/device validation.
- Current-version sessions reject the legacy development fallback even if its debug flag is explicitly enabled. Default/release fallback is off. No model-generated current score or diagnostic probability is fabricated.
- Facial/DL has no model, active inference, photo collection, storage or upload. None was added or requested to simulate it.
- Future weights remain 50% questionnaire ML / 50% DL, with `combinedAvailable = false`. Missing DL is never replaced with fabricated or reweighted output. Independent Severe-domain referral remains unchanged and tested for all four domains, including the AI-availability detour.

## Synthetic / circular training risk

The user reports earlier client material may derive synthetic training labels from the same questionnaire rules. This cannot be confirmed from absent training artifacts. If labels are a direct function of rubric inputs, model performance can demonstrate rule reproduction while providing no independent clinical evidence. Near-100% performance on such data must not be presented as clinical accuracy. No clinical validation is claimed here.

## Exact material still required

For each of the four named domain binaries: licensed model artifact and checksum; real model name/version and metadata version; current questionnaire version; tensor counts/shapes/dtypes/quantization; ten stable question IDs in exact feature order; raw/reverse feature semantics; all extra features with encoding/normalization/missing/categorical policies; explicit index-to-class mapping and meaning of output (logits/probabilities/scores); approved decision/mapping specification; multiple provider input/output/expected-class/tolerance vectors including edge cases; training/label-generation provenance and code; independent evaluation and leakage-control methodology; intended population, limitations and appropriate use/approval evidence; device/runtime performance evidence. Do not activate on successful loading alone.

Engineering work still needed after those materials arrive: reviewed per-domain adapter/result contract (including `Low` semantics), persisted inference-status design, native vector/device tests and release review. Supplying files alone is insufficient. A combined workflow remains unavailable without both appropriate approved signals and a separately reviewed implementation.

## Changes and validation

Changed `lib/ai/models/ai_model_metadata.dart`, `lib/ai/classifiers/tflite_screening_classifier.dart`, `lib/ai/services/model_loader.dart`, `test/phase_three_ai_test.dart`, `test/phase_three_widget_test.dart`; added `test/ai_model_readiness_test.dart` and this report; updated `AI_MODEL_REQUIREMENTS.md`. No model was enabled, no historical data/rules were changed, and no APK was rebuilt.

`flutter analyze`: no issues found. `flutter test`: **290 passed**, including 15 new model-readiness cases and the existing questionnaire/rubric/Severe/fusion/timeout/UI regressions. Unavailable UI assertions additionally verify no confidence or model version is displayed. Logs: `.dart_tool/ai-readiness-analyze.log`, `.dart_tool/ai-readiness-tests.log`. These are fixture/guard/widget tests, not actual-model native validation or clinical evaluation.
