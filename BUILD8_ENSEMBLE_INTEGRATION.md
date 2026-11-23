# Build 8 source-identical ensemble rebuild

Date: 2026-11-11. Desktop and Android exhaustive model acceptance passed.
Final application/live QA and packaging status are recorded below. This is
client-review screening software, not a diagnosis or clinical accuracy claim.

## Baseline and scope

Branch `build8-ensemble-models`, baseline
`199453fb4720f450e4383cd416554e38cf32c284`. The separate verified Build 7
Refined worktree and approved APKs are preserved. No retraining, recalibration,
smoothing, fabricated outputs or standalone-model fallback for new screenings.
Facial/DL and 50/50 fusion stay disabled.

Original exports failed native FlatBuffer verification on 2026-11-03. Historical
failure evidence remains under `docs/verification/`. The authorized official
rebuild supersedes that blocker; the original exporter's serialization defect
has not been proven or manually patched.

## Proven mapping and conversion

Each source contains an exact FLOAT32 [1024,4] probability table. Its graph is
FULLY_CONNECTED with weights `[512,256,128,64,32,16,8,4,2,1]`, zero bias and no
activation; CAST float32 to int32; GATHER axis=0/batch_dims=0; RESHAPE [1,4].
Thus row = 512*Q1 + 256*Q2 + 128*Q3 + 64*Q4 + 32*Q5 + 16*Q6 + 8*Q7 +
4*Q8 + 2*Q9 + Q10. Q1 is the most significant bit; Q10 the least significant.
The actual graph/constants prove the mapping. Every row is visited exactly once.

`tool/ensemble/rebuild.py` verifies original hashes/graph options and extracts
unaltered float32 tables. Official TensorFlow 2.18.0 conversion uses
`tf.compat.v1.lite.TFLiteConverter.from_session`, Python 3.11.9, NumPy 2.0.2.
Dependencies are pinned in `tool/ensemble/requirements.lock.txt`.
BUILTINS only: MUL, SUM, CAST, GATHER. No Select TF Ops, quantization or
optimization. Desktop DELEGATE entries are interpreter execution delegates.
No manual FlatBuffer construction and no model retraining.

Reproduce in an isolated Python 3.11 environment with pinned dependencies:
`python tool/ensemble/rebuild.py`. Candidates are written under
`.dart_tool/ensemble-rebuild/candidates`; promotion is a separate acceptance gate.
Serialization bytes may differ across conversion environments; only explicitly
reviewed artifact hashes may be accepted by the application and rules.

Official references: https://www.tensorflow.org/api_docs/python/tf/compat/v1/lite/TFLiteConverter
and https://www.tensorflow.org/install/pip.

## Artifact provenance

Originals: `model_sources/ensemble/client-originals/`, 18,004 bytes each, immutable
reference only, outside Flutter assets. Rebuilt files (17,780 bytes each):
`assets/models/ensemble/<domain>_rf_xgb_lr_ensemble_v2.tflite`.

| Domain | Source SHA-256 | Rebuilt SHA-256 |
| --- | --- | --- |
| Social | e4354f186d07a2ed010146083dfee96b635613c4620023eb189de50df8078331 | edd770d3edde63899ed5111f00ea7dfa311da29e7aa272c815bc878aa04102d1 |
| Speech | a6d4bc85d4ed0b678adf74a805363b922dcf6712bfcd2423d3b47e1c08fb56e0 | 593118af7d9885c1dc9d3c552f278445428bdc6a8812e4078fddfcd0cc40f2c3 |
| Cognitive | 728bac02e1815f2e3e0be95e9f7e00888a75c2f28a410fe865f02b5636c994d8 | db997eb0b8bbc238d4559802ffd47123b6413caf8115d4daddb13f77c615cc40 |
| Motor | a752db6441c8b25a73db4b82f44fdeee6df24ac6161c422839ad95500ba9dabd | d920461fd07c1d4ef17ecfb44f7e04478212ca2bad1cbf26e0f2de901902f7e7 |

## Contract and exhaustive acceptance

Input `questionnaire_answers`, FLOAT32 [1,10], raw Q1..Q10, Yes=1/No=0.
No reversal, risk_score, age, gender or profile input.
Output `severity_probabilities`, FLOAT32 [1,4], Low/Mild/Moderate/Severe.

| Domain | Desktop parity | Android parity | Maximum absolute difference | Argmax mismatches |
| --- | --- | --- | --- | --- |
| Social | 1024/1024 | 1024/1024 | 0.0 | 0 |
| Speech | 1024/1024 | 1024/1024 | 0.0 | 0 |
| Cognitive | 1024/1024 | 1024/1024 | 0.0 | 0 |
| Motor | 1024/1024 | 1024/1024 | 0.0 | 0 |

Tolerance 1e-6; measured outputs identical. All finite, in [0,1], normalized to
source precision (largest sum error <4.5e-8), identical unique argmax. Native
creation/allocation/invocation/repeat/disposal passed on existing tflite_flutter.
Evidence: `docs/verification/build8-rebuilt-desktop-parity.json` and
`docs/verification/build8-rebuilt-native-parity.json`.

## Application and persistence

New sessions lock `questionnaire-ensemble-v1`. Results persist
`resultMethod=questionnaire_ensemble`, domain argmax class, inferenceStatus=success,
rebuilt hash and independently calculated display score/10. Probabilities are
not persisted or shown. Errors fail closed with existing retry, no XGBoost fallback.

Saved Build 7 results retain questionnaire_ml and original hashes. Saved results
load before inference. No old result is relabelled/reinterpreted; an old session
without a result cannot silently run the new model. Completed results remain
immutable and duplicate writes must be identical. Parent/child isolation remains.
Rules add a version-locked ensemble validator with exact rebuilt hashes. It does
not force the ensemble class to equal the score band. Build 7 validation is unchanged.

Display reverse scoring remains Social9; Speech4/7/10; Cognitive4/5/10;
Motor1/3/5/7/9. Four score/10 progress bars remain. Any single final ensemble Severe
class recommends Referral regardless of other domains/display scores.
Questionnaire remains `autisense_screening_10x4_v1`, 40 questions.
PDF retains Child Information, Screening Summary, Overall Guidance, Activity
Summary and the existing non-diagnostic disclaimer. No probabilities, model
internals or hashes appear in parent-facing result/PDF content.

## Limits and production dependencies

The mobile source files contain final RF+XGBoost+Logistic Regression ensemble
lookup outputs, not three separately executing learners. Table parity does not
establish learner-training parity or clinical accuracy. Training data, learner
artifacts, fusion weights and clinical evaluation are not supplied or invented.
Production requires restricted/billed Maps credentials, release signing,
approved assessment content/policy, approved Urdu health-sensitive wording,
physical-device QA and iOS/macOS verification. Automatic assessment progression,
facial/DL inference, 50/50 fusion, debug shortcuts and Delete Child remain off.

## Validation status

- Clean/pub get passed (existing local Windows plugin-junction workaround).
- Flutter analyzer: no issues.
- Flutter tests: 441 passed.
- Separate client-review config run: 1 passed (already included in full suite).
- Firestore emulator security: 61 passed, isolated demo project.
- Maps JavaScript: 4 passed.
- Android regression: 19 passed (4 exhaustive models, 4 ensemble application,
  4 historical Build 7 application, 4 presentation/PDF, 1 Edit/photo, 2 Maps).
- Signed-in read-only before/after: 2 passed. One new live 40/40 ensemble
  screening saved; previous two completed records and their result documents
  unchanged. Four rebuilt hashes and questionnaire_ensemble verified on server.
- Normal-app cold restart: saved result ready, zero inference starts.
- Firestore rules deployed after security/native compatibility gates; live readback
  exactly matches local SHA-256 8708d72c2f63277b71494fd864a5e64dd676a011c040affa23d0d3a6d8790a59.
- Final named APK and exact-artifact smoke: passed; see final handoff below.

Original failed reports remain historical, not current acceptance.

## Final client-review APK and live acceptance

Version **0.9.0+8**. Final normal-app debug/client-review artifact, signature valid.

- Project: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Client-Review-Build8-Ensemble.apk`
- Desktop: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Client-Review-Build8-Ensemble.apk`
- Size: 224,800,246 bytes (214.39 MiB).
- SHA-256: `d5682c1cd850f1ae19b2f344a7f8f86b1a6df382f2eb0eb696f7b51a04fba262`
- Generated, named project, Desktop and installed APK hashes match exactly.
- All four bundled rebuilt hashes match the exhaustive acceptance reports.
- Invalid source exports are not bundled; immutable reference hashes unchanged.
- Approved Build 7 and Build 7 Refined APKs remain unchanged.

Exact named APK smoke passed: signed-in Home, latest ensemble result and historical
Build 7 result, zero reload inference, four score bars, Severe to Referral, lazy
Maps tiles, Edit Child/DOB year/photo UI, Settings/About, three completed history
rows, and clean two-page PDF generated through the Android share chooser. The
chooser was dismissed without sending. No facial scan, Delete Child or debug/test
UI. Final app left on Home. No physical-device or iOS verification was performed.

Evidence: [artifact](docs/verification/build8-final-artifact.json),
[checks](docs/verification/build8-rebuild-tests.json),
[live readback](docs/verification/build8-live-readback.json),
[exact APK smoke](docs/verification/build8-final-smoke.json),
[rules readback](docs/verification/build8-rules-after.json).

Client-review acceptance is complete. This is not production-ready or a claim of
clinical diagnostic accuracy. No commit, push or branch switch was performed.
