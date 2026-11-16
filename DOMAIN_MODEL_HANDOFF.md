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

# Current supplied domain artifacts — 2026-09-15

The four real models are `assets/models/ml/{social,speech,cognitive,motor}_xgboost.tflite`.
The client confirms Q1–Q10 plus risk_score, one FLOAT32 [1,11] input and [1,4]
output. Training answer encoding remains unconfirmed; an artifact hash identifies
each binary without inventing a provider version. Activation remains disabled.

See [BUILD7_ML_INTEGRATION.md](BUILD7_ML_INTEGRATION.md) for current evidence and
blockers. The earlier proposed metadata contract below is retained as historical
handoff material; its [1,10] layout does not describe the supplied artifacts.
`tool/domain_model_probe.dart` is a synthetic verification tool, not a production
adapter. Importing assets does not change historical records or model status UI.

---
# Four-domain model handoff — not active

The asset audit on 2026-09-11 found **zero** `.tflite` / `.lite` model binaries in `assets/`. No approved model, training result, confidence, probability or validation claim has been fabricated. Runtime `assets/models/model_config.json` remains disabled. The questionnaire remains `autisense_screening_10x4_v1`, 40 answers, ten per domain. The unchanged questionnaire rubric supplies current results and the independent any-Severe referral override.

## Required files

| Domain | Actual binary required | Provider metadata required | Ten stable feature IDs (provider must specify exact tensor order) |
|---|---|---|---|
| Social | `assets/models/social_model.tflite` | `social_model.json` | `social_01` through `social_10` |
| Speech | `assets/models/speech_model.tflite` | `speech_model.json` | `speech_01` through `speech_10` |
| Cognitive | `assets/models/cognitive_model.tflite` | `cognitive_model.json` | `cognitive_01` through `cognitive_10` |
| Motor | `assets/models/motor_model.tflite` | `motor_model.json` | `motor_01` through `motor_10` |

Each JSON belongs beside its binary. No dummy binaries or invented provider metadata were added. `lib/ai/models/domain_model_contract.dart` declares the four paths and ten-ID contracts, rejects obsolete 15-feature contracts, and validates required handoff fields. Its `inferenceEnabled` is false. It is an internal preflight contract, **not a new trained classifier or activation mechanism**. The older single 40-input adapter remains disabled and is not a four-domain runner.

## Provider requirements for every model

- Licensed original binary, SHA-256, model name/version, metadata revision, provider identity and approval evidence.
- `domain`, `questionnaireVersion`, `modelVersion`.
- Actual tensor count, input/output shape and dtype, including quantization scales/zero points where relevant. The prepared simple domain contract expects one `[1,10]` input and one `[1,4]` output. These are interface requirements, **not inspected tensor facts**. Other layouts require explicit reviewed adapter work; never pad/truncate ten answers to fifteen.
- `featureOrder`: all ten current stable IDs exactly once in the provider's input order; authoritative question text and raw/reverse-answer semantics. Do not infer preprocessing from display scores.
- `encoding`: explicit Yes/No values and any other encodings, with mathematical definitions.
- `normalization`: explicit none or the complete transformation and constants; `missingValueBehavior`: explicit reject/impute behavior with approved details. These must be declared, not guessed.
- `classIndexOrder`: exact index-to-Low/Mild/Moderate/Severe mapping, `outputInterpretation`: logits or probabilities, and the decision/tie rule. A model output is not automatically calibrated diagnostic probability.
- `validationVectors`: multiple provider cases containing ten input values, four expected outputs, expected class, numerical tolerances, and boundary/tie/error cases. Provider output/class claims must be run against the actual interpreter and compared independently; JSON parsing alone is insufficient.
- Training/label provenance, separate evaluation and leakage checks, intended population, limitations, and client/supervisor approval.

## Activation still requires implementation and review

After the provider supplies all four compatible artifacts, implement/review the typed four-domain interpreter/preprocessor using the declared contract, inspect real tensors, run every provider validation vector, verify current questionnaire/version locking, test Android/runtime performance, and obtain approval before connecting results to parent UI. Never enable inference merely because a file loads. Current-domain Severe referral must never be downgraded by a model or averaging.

Facial-image-based ASD inference is not enabled in the application. Profile photos are avatar-only local files and are not accepted by the model contract. The unimplemented `NonImageSecondaryScreeningSignal` interface accepts numeric questionnaire features only, has no installed provider and is not surfaced as active. No profile photo, facial landmark, expression or appearance is used for ASD/severity inference. No simulated facial result or 50/50 result is generated.

The image picker integration follows the official [Flutter image_picker documentation](https://pub.dev/packages/image_picker); its camera flow is exclusively for optional profile identification, not screening.
