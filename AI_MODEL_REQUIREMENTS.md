# Questionnaire AI release requirements

Real ML inference is **not active**. The repository contains no trained model, labels, training documentation, calibration, or validation evidence. Supplying a binary alone is insufficient. The current client-approved English wording has **10 questions per domain, 40 total**, version `autisense_screening_10x4_v1`. Its project rubric is non-diagnostic and not a validated instrument or an ML prediction.

The earlier 15-answer domain contract is obsolete. Separate future domain models must use 10 questionnaire answers per domain; their tensor shapes and any age/gender/family-history/diagnosis feature order/types remain metadata-driven until supplied. The existing aggregate adapter below is explicitly `[1,40]`; it is not a guessed implementation of four separate domain models.

## Inputs needed from the model owner

1. A licensed, reviewed questionnaire `.tflite` binary, installed at `assets/models/questionnaire_model.tflite`.
2. Exact input and output tensor counts, dimensions and datatypes, including any quantization parameters. The current adapter accepts only float32 `[1,40]` -> float32 `[1,4]`; another actual contract requires implementation and tests rather than guessed coercion.
3. The 40 feature/question numbers in model input order, exact corresponding question texts and questionnaire version. The current configuration must match the existing `ScreeningQuestions.version` and every question text; a different validated instrument needs a deliberate versioned migration that preserves history.
4. Explicit Yes/No numeric encoding. No default mapping is assumed.
5. Four output labels in actual tensor-index order, using the app labels `No ASD Indicators`, `Mild`, `Moderate`, `Severe`. Do not rename arbitrary model classes into these labels without the model owner's documented mapping.
6. Output interpretation and decision policy. The current adapter supports only a probability vector and a unique argmax. NaN, infinity, out-of-range values, sums outside 1 +/- 0.001 and ties are rejected. Logits, quantized outputs, binary outputs and other policies need a separate reviewed adapter.
7. Model name/version, metadata version, confidence interpretation/calibration report, intended population, limitations, training/evaluation documentation, and clinical/model-owner approval for the actual questionnaire and use case. The code's metadata checks do not establish clinical validity.
8. Provider-authored known input/output test vectors with explicit `expectedClass` and tolerances, including boundaries/edge cases, representative device performance targets, and deployment compatibility results. Run native inference tests on Android and iOS before enabling a release.

## Configuration contract

Edit the existing disabled `assets/models/model_config.json`. Populate all fields from supplied documentation:

| Field | Meaning / adapter requirement |
| --- | --- |
| enabled | false until binary, metadata and release validation are ready |
| modelName | nonempty, <=120 characters |
| version, metadataVersion | nonempty, <=80 characters each |
| questionnaireVersion | exact version of the answers the model was trained/evaluated for |
| inputType, outputType | float32 for this adapter |
| inputShape, outputShape | [1,40] and [1,4] for this adapter |
| featureOrder | permutation of question numbers 1 through 40 |
| questionTexts | exact corresponding texts, in featureOrder order |
| yesValue, noValue | distinct finite float32-representable numbers |
| outputLabels | the four documented class labels in actual model output order |
| outputInterpretation | probabilities for this adapter |
| decisionRule | unique-argmax for this adapter |
| validationVectors | 1–20 objects with `input` (40 encoded values), `output` (four probabilities), `expectedClass` (explicit provider label), `tolerance` (>0 and <=0.001); all values finite |

Model output probability is displayed as model confidence, explicitly **not a calibrated likelihood of autism**. No medical accuracy or diagnostic claim is made. The runtime independently verifies tensor counts, shapes and datatypes. A configuration or inference failure never silently triggers development scoring.

Native inference verifies every supplied validation vector against the loaded model before processing screening input; mismatch fails closed. No fabricated vectors are installed in production configuration. These checks establish contract consistency, not clinical validity.

Every validation vector must additionally contain `expectedClass`, matching the provider-declared label at the unique maximum of its expected output. Runtime checks verify both output tolerance and predicted class; merely loading a binary is insufficient. A missing/inconsistent class or tied expected output is rejected.

## Four-domain delivery and unresolved contracts

The numbered inputs above describe the existing **aggregate adapter**, not four implemented domain adapters. Future domain concepts are `Low`, `Mild`, `Moderate`, `Severe`, with provider-specified tensor-index order. The aggregate adapter's legacy `No ASD Indicators` vocabulary is not assumed equivalent to `Low`. A reviewed domain adapter/result schema is required before activating those models; do not relabel a provider's classes to bypass validation.

Request `social_model.tflite`, `speech_model.tflite`, `cognitive_model.tflite`, and `motor_model.tflite`, each with its own versioned metadata, ordered labels, provider validation vectors (input/output/expected class/tolerance), provenance and evaluation documentation. None is currently supplied. For each model require exact tensor counts/shapes/dtypes, ten stable question IDs and their feature order, raw-answer versus reverse-scored feature semantics, encoding, normalization, missing-value handling, categorical mappings, and any additional feature specifications. Age/gender/family-history/diagnosis requirements are unknown, not inferred absent from a missing binary. Any extra-feature contract is incomplete until fully documented and implemented/tested.

The current result schema persists questionnaire/model/metadata versions but **does not persist inference status**. Status is transient in `MLResultController`; failed/unavailable attempts write no ML record. A reviewed persistence/schema contract for status is still required before real-model activation. This audit does not change Firestore rules or historical records.

Earlier client material reportedly used synthetic labels derived from questionnaire rules. No training dataset, pipeline, model or evaluation report is installed to verify this. If confirmed, predicting those labels measures reproduction of the rubric, not independent clinical validity. Near-perfect synthetic-label accuracy must not be advertised as clinical accuracy. Request label-generation code, data provenance, independent evaluation methodology, leakage controls, intended population, limitations and appropriate approval evidence. See `AI_MODEL_READINESS.md` for the audited inventory and blockers.

Current-version sessions never use the obsolete development-ML fallback, even with `ALLOW_DEVELOPMENT_ML=true`. The current project rubric is computed separately using the supplied per-domain reverse items and bands. Historical development results retain their original labels; legacy test thresholds are compatibility history only.

## Facial screening and combination

Autism inference from facial appearance remains unavailable. Camera/gallery collection, MobileNetV2 facial classification, image preprocessing and facial-result persistence are absent. No facial model is requested to enable that feature. The latest client future-fusion configuration is **50% questionnaire ML / 50% DL**, replacing the older weighting baseline. `FutureFusionPolicy` keeps combined output unavailable: no approved DL signal exists, and no missing signal is assigned zero or silently reweighted. Any Severe questionnaire domain still routes to professional referral.

The safe alternative currently implemented is questionnaire-only screening with an explicit Skip flow and an unavailable combined result. No binary facial score, ordinal severity conversion, clinical cut points, or fabricated combined confidence is produced. A future combined evidence workflow would require an appropriate non-image health input, an approved mapping/calibration specification and a separately reviewed implementation.

## Runtime limitations to validate before release

- Model loading/validation/native inference run in a worker isolate; native interpreters close in `finally`.
- UI operations have 20-second deadlines. Timing out does not forcibly cancel native inference; retries join the same pending classifier future while it is still running. A persistently hung native model requires restarting the app. UI navigation remains usable, and disposed/logged-out result screens do not start late writes.
- A result is saved once per completed session at `ml_results/questionnaire`; identical retries are allowed, changes/deletes are denied. Model upgrades do not overwrite historical results. A new screening is needed for a new result.
- Firestore rules enforce ownership and schema, not that a modified client actually ran an approved model. Do not treat client-generated records as clinical proof.
- No actual-model accuracy, native tensor execution or iOS runtime behavior has been verified without supplied model artifacts and appropriate devices.

Package API reference: https://pub.dev/packages/tflite_flutter
