> Final packaging update (2026-09-16): the named Build 7 client-review APK has now been created, verified and smoke-tested. See [CLIENT_REVIEW_HANDOFF.md](CLIENT_REVIEW_HANDOFF.md) for the authoritative final paths, SHA-256 and checks. The integration notes below were recorded before final packaging.

# Build 7 real domain-model integration

Status as of 2026-09-16: authoritative encoding resolved; real application ML
is enabled for newly created current-version sessions. Signed-in normal-app
Android QA passed using a separate synthetic child. No final named client-review
APK has been created. See [live QA evidence](docs/verification/build7-live-qa.md).
The working app version is 0.9.0+7; a debug build is not a final client artifact.

## Confirmed model contract

Training answer encoding: **Yes = 1, No = 0**. Pass Q1–Q10 **raw**, in domain
question order. Reverse-scoring is used **only** for the appended risk_score.
Input is one FLOAT32 [1,11] tensor, feature order Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8,Q9,Q10,
risk_score. Output is one FLOAT32 [1,4] probability tensor. Class index order:
**Low, Mild, Moderate, Severe**. Do not softmax again or present probability as
probability of autism. No photo, face, age, gender or identity enters inference.

Questionnaire: autisense_screening_10x4_v1; 40 questions, 10 per domain.
Reverse items: Social 9; Speech 4,7,10; Cognitive 4,5,10; Motor 1,3,5,7,9.
Risk bands remain 0–2 Low, 3–5 Mild, 6–7 Moderate, 8–10 Severe.

## Artifact provenance and first gate

Each client-supplied model is 117,488 bytes, copied unchanged. There is no
invented provider version, converted pickle, mock model or clinical accuracy claim.

| Domain | SHA-256 |
| --- | --- |
| Social | 251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f |
| Speech | 734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321 |
| Cognitive | fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124 |
| Motor | 63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312 |

Files: assets/models/ml/{domain}_xgboost.tflite. The client vectors are stored in
assets/models/ml/validation_vectors.json. All 16 supplied vectors passed on the
Android native interpreter BEFORE enabling application inference: 4/4 per domain,
all classes correct, all 64 output comparisons within 1e-5. Actual native evidence:
docs/verification/build7-authoritative-model-vectors.json.
The earlier exhaustive compatibility probe tested 1,024 inputs/domain under each
of two labelled hypotheses. Those results remain historical technical evidence;
they did not establish training encoding. The supplied conversation contract now
does. See docs/verification/build7-preflight-history.md.

## Runtime, persistence and safety

DomainQuestionnaireClassifier is the normal default classifier. After complete
40-answer validation, it constructs raw features and runs four private native
interpreters on a background isolate. It verifies bytes against the known hashes,
metadata, tensor contract and all authoritative vectors before live inference.
Probabilities must be finite, in range, sum to one within 0.001, and have unique
argmax. The 12-second total deadline includes asset loading and isolate startup;
worker cleanup, timeout, visible failure and Retry remain. There is no substitute
classification on model failure. Logs contain no answers, identity or images.

New sessions lock classifierVersion=questionnaire-ml-v1 (an application protocol,
not a provider model version). Only those completed current-version sessions can
run the new classifier. Historical completed sessions and older draft provenance
stay unchanged. Existing saved results are reused, not inferred again.

New result path: parents/{uid}/children/{childId}/screening_sessions/{sessionId}/
ml_results/questionnaire. Payload stores questionnaireVersion, resultMethod=
questionnaire_ml, ownership/session IDs, createdAt and all four domains containing
riskScore, predictedClass, modelArtifactHash and inferenceStatus=success. No raw
probability arrays or invented overall AI score are saved. Result writes use the
existing single-result immutable retry behavior.

53/53 local Firestore security tests passed. New rules permit only owned,
complete, current-version ML session results with exact domain/hash structure
and score/class consistency. Historical validators and delete denials remain.
Rules do NOT attest execution of a model or recompute all answer risks; the
production classifier validates features and hashes. Server recomputation hit
Firestore's expression limit during development and was not included.
Rules deployed to autism-care-app-a7c34 and read back byte-for-byte equal; evidence
is docs/verification/build7-rules-match.json. No destructive backend was deployed.

Any single model-produced Severe domain recommends Referral without averaging.
Successful result and landing UI display the saved four domain classes. New ML
PDFs identify Questionnaire-based ML screening and show scores/classes with a
non-diagnostic disclaimer. Historical reports do not falsely claim model use.
Facial/DL inference and development ML substitutions stay disabled. Assessment
content/policy remains pending approval; automatic progression stays disabled.

## Edit and Delete Child

Edit Child on the active-child card updates name, DOB, gender and optional local
photo (add/replace/remove). It preserves child ID, owner, creation metadata,
health-background fields, screenings and intervention attachments. Age 2–6 and
visible DOB year remain. Photo access is parent/child scoped and independent of ML.
A failed photo save after a successful profile save is reported accurately.

Delete Child remains omitted. See CHILD_DELETION_DESIGN.md for actual descendant
paths and an authenticated, idempotent queued recursive-deletion design with
write freezes, ownership checks, retries, verified completion and local cleanup.
No deletion backend or destructive rules were added or deployed.

## Verification and remaining gates

See final validation status appended below when checks finish. Native application
fixtures use REAL production TFLite inference with isolated memory Auth/Firestore;
they must not be misreported as live Firebase account verification. All subsequent
native invocations use --no-uninstall to preserve installed app data. Manual
sign-in and normal-app full-flow verification precede any final named APK.

Remaining external decisions: approved assessment content/threshold policy,
approved Urdu health-sensitive wording, production Maps billing/key, production
signing and iOS verification, and approval/implementation of complete deletion.
No clinical diagnostic accuracy is claimed.

## Completed automated checks (2026-09-15)

- flutter clean and flutter pub get completed. Windows plugin junctions restored
  locally after the existing symlink-support restriction; no system setting changed.
- flutter analyze: no issues. flutter test: 384 passed after the live result-refresh regression fix.
- Client-review configuration: 1 passed with config/client-review.json.
- Firestore security: 53 passed; deployed rules readback exactly matched.
- Maps JavaScript: 4 passed.
- Native first group: 9 passed (4 authoritative domain tests covering 16 vectors,
  4 real application ML/Severe/save/reload/PDF tests, 1 Edit Child photo workflow).
- Saved result landing and Referral-return checks passed at 360/390/430dp, including
  Urdu RTL, dark mode and large text. English/Urdu Edit Child layout checks passed.
- A new result-refresh Future-returning setState assertion was caught and fixed.
- Windows widget photo replacement encountered an OS rename/access error. The
  complete Edit Child photo add/replace/remove workflow was therefore verified on
  Android, where it passed; core local-photo unit regressions also passed.

Android regression and signed-in account results are recorded below.
No final named client-review APK has been created.

## Final automated / debug-build status

- Native regression group: 10/10 passed (4 exhaustive model tests, 2 Maps native
  failure-path tests, 4 existing UI fixtures: normal/dark/large/Urdu). Combined
  with the first group, **19 native tests passed**, of which 12 directly cover
  models or the real ML application flow. No skips in these enabled suites.
- Normal Android debug APK built with ignored Maps demo configuration and
  config/client-review.json. Manifest confirms **0.9.0+7**. Signature verifies.
  Installed with adb install -r on emulator-5554; signed-in restoration passed.
  Each of its four bundled model hashes matches the supplied source artifact.
- APK evidence: docs/verification/build7-debug-artifact.json. This is a normal
  debug artifact, not a final named client-review release. No phone/iOS was tested.
- Live normal-app QA passed with a separate synthetic child: two 40-answer
  screenings (Social Severe and Motor Severe), server-saved result reload,
  immediate landing refresh, Referral, actual PDF generation/text checks, child
  name/DOB/gender/photo edits and cold-launch history restoration. Existing
  pre-test child records were not edited. See the dated live QA evidence.
- Live QA exposed a cached-null landing result after first completion. A result
  readiness revision now invalidates that bounded read. The regression failed
  before the fix and passed afterward; fresh normal-app completion also passed.

Latest correction logs: build7-live-analyze.log, build7-live-flutter.log,
build7-live-review.log, build7-live-debug-build.log. Earlier integration logs:
build7-analyze-final.log, build7-flutter-final.log,
build7-review-final.log, build7-security-final.log, build7-maps-js-final.log,
build7-native-final.log, build7-regression-native-final.log,
build7-debug-build-final.log. Native test harnesses were replaced by lib/main.dart
in the final debug install; --no-uninstall was used for every native run in this
continuation. Previous preflight's accidental uninstall remains historical.
