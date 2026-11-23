# Build 13 Spark routine/archive update (supersedes earlier deletion gates)

Verified client-review version: **0.9.0+13**.
APK: `AutiSense-v0.9.0-Build13-Routine-Fix.apk`.
Checks: analyzer clean; Flutter 554; security 67; backend emulator 9;
Android 18 unique; Maps JS 4. Project, Desktop and installed APK hashes match.
Signature valid with the existing client-review/debug signer.
SHA-256: `3f9a9947a1910408906e9ddb4acf140be33ac004c2733cfdf0b8a007966333e3`.
No physical-phone verification is claimed.

The owner explicitly requires Spark, no Blaze upgrade and no Cloud Functions
production deployment. Permanent Delete Child stays disabled. Home provides
reversible Archive Child; Settings provides Archived children/Restore Child.
Archiving does not erase profiles, screenings, photos, routines or follow-ups.
See `BUILD13_SPARK_ARCHIVE_AUDIT.md` for schema, ownership and deletion limitations.

Routine details provide Record participation near the top. Offered is not final;
all assigned activities require Participated/Declined/Stopped early/Skipped to
finish. Full participation is green; skips/declines are amber. Viewed selection,
heading, scheduled date and action scope agree; calendar/unfinished indicators
are distinct. Receipts reload from storage after activity navigation.

Only reviewed Firestore rules were deployed, with exact live readback. No real
production child was deleted or archived during QA. Physical-phone QA remains
separate; use the checklist in `BUILD13_ROUTINE_DELETE_FIX.md`.


---

Historical handoff sections follow; Build 13 scope above takes precedence.

# Build 12 personalized supportive routine ? 2026-11-17

Historical Build 12 artifact: **0.9.0+12** (superseded by Build 13 below/above).

Latest eligible completed full screening is the owner-confirmed baseline policy.
Individual question answers select existing supportive activities; observation-only
Motor Q5/Speech Q10 prioritize professional assessment. Frozen baseline and 15 dated
assignments are child-specific and device-local. No manual assignment editor.

Parent-confirmed participation supports green completed days and amber skipped/
partially finished days. Video viewing alone never completes an activity. The
app-open streak is profile engagement, not activity or clinical improvement.
After Day 15, a separate exact-question-subset follow-up compares raw responses.
No ensemble inference runs on partial follow-up answers; no clinical outcome,
automatic phase progression or diagnostic accuracy is claimed. Earlier records
and the four real ensemble models/18 videos are preserved.

**Delete Child is still NOT active in this APK.** The reused secure backend and
new local routine/follow-up cleanup pass emulator ownership/retry tests. Explicit
owner approval for production function/rules deployment and controlled verification
is required before issuing an enabled build. No live child was deleted.

Validation: analyzer clean; 532 Flutter; 17 Android; 62 Firestore security;
9 trusted-backend emulator; 4 Maps JS tests passed. Exact APK installed and visually
checked: signed-in restore, automatic routine, child isolation, future-day colors,
no false completion after video, app-open streak, PDF share and real map tiles.
All fast-forward day/follow-up QA used isolated data. Emulator only.

Project: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build12-Personalized15Day.apk`

Desktop: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build12-Personalized15Day.apk`

Size: 475363948 bytes.

SHA-256: `a350d1ae041bb8e2d109297fe297c87e65ad723586a9511574943d178118a79b`.

Valid client-review/debug signature; generated/project/Desktop/installed hashes
match. Previous APKs remain intact. Data is device-local without automatic
cross-device routine/streak sync. See BUILD12_PERSONALIZED_ROUTINE.md and
 docs/verification/build12-*.json for exact test evidence, changed files and gates.

Earlier records below are historical.

---

# Build 11 parent-selected routine delivery - 2026-11-17

Current delivery: **0.9.0+11**.

Start/Continue 15-day cycle is restored as a parent-selected routine using the
existing 40 activities and 18 videos. It is not a prescribed treatment program.
All 15 days are accessible, including rest days; activity choices, optional notes
and participation are child/cycle/day specific and device-local. There is no
application cross-device synchronization. Historical server cycles remain unchanged.

**Delete Child is NOT active in this APK.** The secure owner-checked recursive
backend, paired tombstone rules, confirmation UI and local cleanup/retry journal
are implemented and emulator tested. Production deployment has not been approved
or performed, so the Home icon is intentionally hidden. Deployment, Node 22 runtime
verification, controlled live checks and a separately enabled build are required.
Do not tell clients they can delete a child with this delivery.

Analyzer clean; 472 Flutter, 62 rules and 9 backend tests passed. Android: 12 unique
cases / 13 successful executions. Exact APK installed and visually checked;
signed-in profile restored, planner Start/Continue/video/restart and screening
history verified. All model/video hashes unchanged. No real records were deleted.

Project: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build11-15Day-Planner.apk`

Desktop: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build11-15Day-Planner.apk`

Size: 475326400 bytes. SHA-256: `53f9c5c3403dcbf83bb6e1e66f4992e2dcfd83266780b37faa67aaf3e03e40b9`.

Valid client-review/debug signature; generated/project/Desktop/installed hashes
match. Previous approved APKs preserved. Emulator verification only.

See FIFTEEN_DAY_AND_DELETION_FIX.md and docs/verification/planner-deletion-*.json
for deployment gates, files, limitations and exact evidence. Earlier records below
are historical.

---

# Build 10 exercise formatting delivery - 2026-11-16

Current delivery: **0.9.0+10**, AutiSense-v0.9.0-Build10-Formatting-Fix.apk.

Bold titles and section headings; numbered instructions and bulleted precautions.
All questions and safety content preserved. Concern response hidden in presentation
only. Catalog, original DOCX sources, scoring, ensemble models, Firebase, PDF and
saved screening data unchanged. No editable DOCX deliverables were changed.
All 40 activities and 18 videos retained. New 15-day program remains disabled
pending the approved schedule.

Analyzer: no issues. Flutter: 458 passed. Android integration: 11 passed. All 40
detail screens checked on Android; Motor Q2 and Speech Q9 visually verified in
the final installed APK. Small/large-text/dark/RTL cases passed.

- Project APK: C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build10-Formatting-Fix.apk
- Desktop APK: C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build10-Formatting-Fix.apk
- Size: 475303772 bytes.
- SHA-256: 64265c3fa22a2a895a160bdcaa784a5efeaa9e4c319ab9c80d623624c07cc42a

Valid client-review/debug signature; generated/project/Desktop/installed hashes
match. Previous approved APKs preserved. Emulator only, no physical-device claim.
Details: FORMATTING_FIX.md and docs/verification/formatting-*.json.

Earlier delivery records below are historical.

---

# Daily Exercises patch delivery ? 2026-11-16

Current patch: **0.9.0+9**, `AutiSense-v0.9.0-Build8-Exercise-Fix.apk`.
Daily Exercises uses the validated offline activity catalog; the unavailable
new 15-day program is explicitly awaiting a reviewed day-by-day schedule.
The library works independently of Firebase schedule availability.

- Desktop: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build8-Exercise-Fix.apk`
- Project: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build8-Exercise-Fix.apk`
- Size: 498481673 bytes (475.39 MiB).
- SHA-256: `ca1629a2a1c0a701d35670e0a5c27f85656bf37be13dc0b764640e50840b6071`
- Valid client-review/debug signature; installed/Desktop/project copies match.
- Analyzer clean; 450 Flutter, 4 targeted Android and 61 security tests passed.
- Offline library/video and participation force-stop/restart verified on emulator.
- New 15-day cycle, Day 1 and all 15 days are **not claimed** as available.
- Physical-device verification remains outstanding for the reporting phone.

See [DAILY_EXERCISES_FIX.md](DAILY_EXERCISES_FIX.md) for root cause, schedule
approval dependency, changed files and verification evidence. Previous final APK
is preserved; earlier records below describe that historical delivery.

---

# AutiSense Build 8 Final client-review delivery ? 2026-11-16

Version **0.9.0+8**, normal Android app built with existing client-review flags
and ignored local Maps demo configuration. This supersedes the earlier ensemble-only
artifact for this delivery. It is client-review software, not a production or
clinically approved release. No facial/DL inference or automatic assessment
progression is enabled.

- Project APK: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Client-Review-Build8-Final.apk`
- Desktop APK: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Client-Review-Build8-Final.apk`
- Bytes: **477,664,052** (455.54 MiB).
- SHA-256: `37daa38b0b3f12e6396ae238bf2749d4789c71e0a51dcb6bc0847fb32b68552e`
- Valid existing debug/client-review signature; package com.example.autism_care_app.
- Generated/project/Desktop/installed APK hashes match. Four rebuilt models and
  all 18 video asset hashes were checked inside the APK. No raw RARs, source
  originals, private signing files, local.properties or .env files are packaged.
- Prior Build 7 and Refined artifacts preserved.

Technical checks: analyzer clean; 444 Flutter; 1 review-config (subset of Flutter);
61 Firestore security; 4 Maps JavaScript; 19 targeted Android tests passed
(2 activity UI, 4 exhaustive models, 4 ensemble application, 6 responsive,
1 exercising all 18 videos, 2 live readbacks). The earlier participation test
race was fixed using an explicit restore state and rerun successfully.
Fullscreen light-theme contrast and landscape control visibility were fixed.

All 40 question-wise entries, 10 Motor written activities and 6 Speech guidance
activities are available through the existing Daily Exercises navigation.
21 supplied videos deduplicate to 18 unique offline assets, totaling 263,512,767
bytes. Offline assets account for the larger APK; no remote hosting is invented.
Written clinical guidance remains in its supplied English; Urdu UI support does
not imply certified Urdu clinical translation. The 15-day schedule is not rewritten.

Participation saves per parent/child in app-private device-local files, appears
in Progress, survives force-stop/restart and stays isolated across children.
Records do not automatically sync across devices or count declined participation
as a negative screening score. Existing Firebase progress records remain intact.

A fresh signed-in 40-answer screening saved the exact questionnaire_ensemble
provenance and four accepted hashes. Cold reload and server readback used zero
new inference. All baseline screening/result documents stayed unchanged.
Four score/10 bars, any-Severe Referral, actual Maps tiles, offline video/replay,
landscape fullscreen/portrait return and exact-APK PDF export passed. PDF was
independently rendered (3 pages), with the four clean sections, stored historical
results and disclaimer, without technical model terminology. No report was sent.

All 18 assets fully decode with AAC audio and no corrupt packet/timestamp errors.
Maximum audio/video endpoint difference is 0.117 seconds. Two detected static
segments also exist in the original sources and were preserved. Automated
metadata/decode checks and preview inspection do **not** establish complete
human-level audio, perceptual lip-sync, content suitability or licensing approval.
Those client content decisions remain explicitly separate from technical QA.

Production dependencies remain: restricted/billed Maps key, release signing,
approved assessment policy/content, approved Urdu health-sensitive wording,
physical-device QA and iOS/macOS verification. Only Android emulator QA was performed.
Source-table parity is not clinical diagnostic accuracy or base-learner training
provenance validation. Detailed original/rebuilt hashes and exact mapping remain
in BUILD8_ENSEMBLE_INTEGRATION.md.

Evidence:
- docs/verification/build8-final-delivery-artifact.json
- docs/verification/build8-final-delivery-qa.json
- docs/verification/build8-final-delivery-live.json
- docs/verification/final-media-technical-qa.json
- docs/verification/final-media-av-timestamps.json
- docs/verification/client-exercise-media-inventory.json

---
## Earlier handoff records (historical)

# Final client-review Build 8 ensemble - 2026-11-11

AutiSense **0.9.0+8** uses the four source-identical rebuilt ensemble TFLite files
for new screenings. Saved Build 7 records remain unchanged; no standalone-model
fallback or historical reinterpretation. Client review only, not production-ready.

Working: Firebase auth/profile, child profiles/Edit/photo, 40-question screening,
four real questionnaire ensemble models, persistent results, any-Severe referral,
score/10 bars, intervention/progress, Maps demo, clean PDF, English/Urdu UI.

Intentionally inactive: facial/DL inference, 50/50 fusion, automatic assessment
progression, Delete Child recursive backend/UI, certified Urdu health wording.

Production dependencies: restricted/billed production Maps key, release signing,
approved assessment content/policy, approved Urdu health-sensitive wording,
physical-device QA and iOS/macOS verification. Export parity does not establish
clinical diagnostic accuracy or base-learner training quality.

Analyzer clean; 441 Flutter, 1 review-config (subset), 61 security, 4 Maps JS,
19 Android regressions (including 2 Maps), and 2 live read-only checks passed.
One new live 40/40 ensemble record saved; old two completed records unchanged.
Detailed mapping, all source/rebuilt hashes and limits:
[BUILD8_ENSEMBLE_INTEGRATION.md](BUILD8_ENSEMBLE_INTEGRATION.md).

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

---
## Historical Build 7 handoff (preserved)

> Build 8 rebuild update (2026-11-11): exact source mapping recovered; official conversion and exhaustive desktop/Android parity passed for all four domains (1024 each, zero differences). New screenings use the rebuilt ensemble; historical Build 7 results remain unchanged. See [BUILD8_ENSEMBLE_INTEGRATION.md](BUILD8_ENSEMBLE_INTEGRATION.md) for current acceptance and packaging status. Build 7 records below are historical.

# FINAL CLIENT-REVIEW BUILD 7 — 2026-09-16

**AutiSense v0.9.0 Client Review, version 0.9.0+7, is ready to share for client
review. This is not production-ready.** This freshly generated artifact supersedes
Build 6 and all earlier artifact references below. No product logic, questionnaire,
model bytes, Firebase configuration or Firestore rules changed during packaging.
The approved source fingerprint was checked before and after validation.

## Final files and integrity

- Project APK: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Client-Review-Build7.apk`
- Desktop APK: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Client-Review-Build7.apk`
- Size: **224,129,748 bytes** (213.75 MiB).
- SHA-256: `7e2d9f236b4e71aaedd0a6df4197b3f70fe60d6444873fc315c3d7b493169146`
- Manifest: versionName **0.9.0**, versionCode **7**.
- Signature: valid, using the existing Android debug/client-review signer.
  Production release signing is still required. This is the normal app debug
  build with client-review safeguards, not a native-test harness.
- Generated, named project, Desktop and pulled-back installed APK hashes match
  exactly. All four bundled model hashes match the verified supplied artifacts.
- Built with `config/client-review.json` and the ignored `.env.maps-demo.json`
  filename. The Maps key was not printed or copied into source documentation.

Machine-readable evidence: [artifact](docs/verification/build7-final-artifact.json),
[tests](docs/verification/build7-package-tests.json),
[live rules comparison](docs/verification/build7-package-rules-match.json), and
[exact-artifact smoke test](docs/verification/build7-final-smoke.json).

## Validation rerun for this final artifact

`flutter clean`, `flutter pub get`, `flutter analyze` and `flutter test` completed.
The existing Windows plugin-link restriction after clean was handled with local
plugin junctions; no system settings or dependency versions were changed.

| Check | Result |
| --- | --- |
| Flutter analyzer | No issues |
| Full Flutter tests | 384 passed |
| Explicit client-review configuration | 1 passed |
| Firestore security | 53 passed |
| Maps JavaScript | 4 passed |
| Native Android suites | 19 passed, no skips |

The 19 native tests include 4 authoritative model tests (16 supplied vectors at
1e-5), 4 real application ML/save/reload/Severe/PDF tests, 4 exhaustive model
checks, 1 Edit Child/photo test, 2 Maps failure tests and 4 display fixtures
(normal, dark, large text, Urdu). The Maps native count is included in 19.
Local/live Firestore rules match exactly; no deployment was performed.

## Exact named APK smoke test

Installed the named Build 7 APK using `adb install -r` on `emulator-5554`.
Verified launcher icon, branded splash, restored signed-in account/QA child,
Home, Screening landing, existing Motor-Severe ML result and history. Opening
the saved result logged a server-result load and readiness with no inference
restart. Severe Referral navigation passed.

Referral initially had no WebView; View Interactive Map created it on demand,
real Google tiles loaded, and Close map removed it. The external Maps fallback
action remained available; missing/invalid-key failures also passed the native
test suite. No forced network outage was introduced during this final smoke.

Edit Child showed the saved name/DOB year/gender and gallery/camera photo chooser.
No profile edit was saved in this final smoke. Settings/About showed 0.9.0 (7),
cleaned support/screening copy and the non-diagnostic disclaimer. PDF generation
produced a valid 423,252-byte report and opened the Android share sheet. Extracted
text confirmed the ML method, four domain results and disclaimer without old
internal model-status wording. The share sheet was dismissed without sending.

No facial-scan step, Delete Child action, debug banner or test tools appeared.
No new screening records were created; the same two synthetic QA screenings
remain. Pre-existing child data and historical interpretations were preserved.
Only an emulator was tested; this does not establish physical-device readiness.

## WORKING

- Firebase authentication and parent profile restoration.
- Child profiles and Edit Child, including optional local photo add/replace/remove.
- Authoritative 40-question screening: `autisense_screening_10x4_v1`.
- Four real questionnaire TFLite ML models: Social, Speech, Cognitive, Motor.
  Yes=1 / No=0; raw Q1–Q10 plus risk_score; reverse scoring only for risk_score.
  FLOAT32 [1,11] to [1,4], class order Low/Mild/Moderate/Severe.
- Persistent ML results with `questionnaire_ml` provenance and model hashes;
  saved-result reload and the approved Screening landing refresh fix.
- Any single Severe domain recommends Referral; historical methods stay intact.
- Intervention/progress features and readable history, subject to approved
  content and assessment safeguards. No unapproved progression is enabled.
- Maps demo Referral with lazy interactive map, bounded errors and external fallback.
- Clean ML PDF generation and English/Urdu UI with existing localization safeguards.

## INTENTIONALLY NOT ACTIVE

- Facial/DL ASD inference.
- 50/50 ML+DL fusion or fabricated model output.
- Automatic assessment phase progression and development assessment shortcuts.
- Delete Child recursive backend and Delete Child UI.
- Certified Urdu health-sensitive wording; English fallbacks/review notices remain.

## PRODUCTION DEPENDENCIES

- Production Maps billing and a restricted production key.
- Production release signing and key management.
- Approved assessment content and a non-overlapping, approved outcome/progression policy.
- Approved Urdu health-sensitive wording, including questionnaire/report content.
- Physical Android device QA.
- iOS/macOS build and runtime verification.

Delete Child remains outside this review build until the authenticated recursive
backend design is implemented, approved and verified. Technical vector agreement
does not establish clinical diagnostic accuracy; no such claim is made.

---

# Historical pre-packaging Build 7 record — superseded by the final artifact above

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

# Build 7 integration preflight — incomplete, do not distribute

Four supplied domain model artifacts were imported on 2026-09-15. Runtime ML is
still disabled. Answer encoding requires training evidence; Delete Child reached
the requested architectural stop because no complete owned-subtree deletion
backend exists. No final Build 7 APK was created. The app version remains
0.9.0+6; test harness APKs are not client-review deliverables.

Verification update: analyzer clean; 358 Flutter tests, 48 local Firestore tests,
1 review-config test, 4 Maps JS tests, and 10 native tests passed (4 model, 4 UI,
2 Maps). All models agree on 1024/1024 combinations under each of two candidate
encodings; training encoding is still unresolved. A normal debug app was rebuilt,
installed and opened to onboarding. The first native run unintentionally used
Flutter's default uninstall behavior, removing local emulator data; cloud records
were not deleted. Subsequent runs used --no-uninstall. Sign-in is required again.
No final Build 7 APK exists and new feature end-to-end QA remains blocked.
See [BUILD7_ML_INTEGRATION.md](BUILD7_ML_INTEGRATION.md) for exact model hashes,
verification results and remaining work. The historical Build 6 Desktop APK
remains the previously shared release; `flutter clean` removed generated project
build artifacts, so older named project-path references below are historical.

---
# AutiSense v0.9.0 Client Review

## Latest APK — 0.9.0+6, 2026-09-11

Build 6 supersedes the Build 5 named artifact below. It changes only Referral map reliability and related tests/build metadata. See `REFERRAL_MAP_RELIABILITY.md` for the evidence and QA environment limitation.

- Referral now opens with search/actions/results and no WebView. Interactive Maps is explicitly requested, with bounded failure, no automatic retries, and lifecycle teardown. External Maps and Directions remain independent.
- Analyzer clean; 346 Flutter tests passed; 1 review-config test passed; 48 local Firestore security tests passed; 4 Maps JS and 2 native Maps tests passed. No live rules changed.
- Emulator candidate checks: 92 seconds idle on Referral without map creation or ANR; real interactive map ready in 12.8 seconds with Lahore markers/results; external Google Maps activity opened; three tab round trips, switching tabs during loading, and background/foreground during loading passed. No new AutiSense ANR was observed in completed checks. The host suffered an emulator-wide/ADB stall after external Maps under very low free RAM; reboot without wiping data was required before repeating lifecycle checks successfully. Physical-device verification remains outstanding.
- Final manifest: `versionName=0.9.0`, `versionCode=6`. Existing client-review configuration/ignored Maps key file used; production signing is still pending. APK signature verifies (v2, existing debug signer).
- Source: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Client-Review.apk`.
- Desktop: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Client-Review-Build6.apk`.
- Size: **210,992,226 bytes**. SHA-256: **512E4E39D2E85699A7A9875DD56263549D4EE87AE3F1D420B4593D236E0D847B**. Generated, named, Desktop and pulled-back installed APK match exactly. Installation succeeded.
- Ready for client review with the documented emulator/physical-device limitations; not production-ready. ML, facial inference and automatic assessment progression remain disabled. No unrelated feature change was made.

## Latest APK refresh — 0.9.0+5, 2026-09-11

This supersedes the Build 4 artifact references below. No product code changed during this refresh.

- Fresh normal-entry-point build after `flutter clean`, successful `flutter pub get` (generated Windows plugin junction workaround), clean analyzer and 340 passing Flutter tests.
- Review configuration: 18 passed; Firestore security: 48 passed on the isolated local emulator; Maps JavaScript: 4 passed; native Android: 6 passed (2 Maps failure/fallback tests and 4 Build 5 display-mode fixtures). No live rules deployed or cloud fixtures created.
- Existing `config/client-review.json` and ignored local Maps key file used. Review safeguards remain enabled, development ML/content/assessment thresholds disabled, zero model binaries, no facial inference or fake model output. Build 5 feedback source includes DOB year, optional private local child photos, cleaned product/result wording and localization. Existing scoring, age validation, Severe routing, history, Firebase, startup, Maps, PDF/notification and assessment safeguards are preserved.
- Named source: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Client-Review.apk`.
- Desktop: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Client-Review-Build5.apk`.
- Size: **226,143,386 bytes**. SHA-256: **10D55E88AF440202230AB54602BE47F7D20D53515DD602EE20DAFE007FB65405**. Fresh generated, named, Desktop and installed APK pulled back from emulator all match.
- Manifest: `versionName=0.9.0`, `versionCode=5`. APK signature validates using v2, one signer; existing debug signing is for review, not production signing.
- Exact APK installed successfully. Observed branded splash, restored signed-in parent/child/history, Home, optional profile-photo screen/gallery-camera choice, registration showing `Sep 11, 2023`, latest Screening landing, cleaned historical Screening results, direct continuation without facial scan, cleaned About and build 5 in Settings. PDF generation succeeded after relaunch and opened Android's share sheet; nothing was transmitted. No debug banner/test menu appeared.
- Current-version domain classifications and Severe referral are verified by review/native fixtures. The real account contains an earlier-version screening, which was not reinterpreted or overwritten. No real child/account data was cleared.
- **Smoke-test blocker:** the initial run logged a screening-history timeout before records arrived. Maps displayed its unavailable/retry fallback, then Android showed an `AutiSense isn't responding` dialog, recurring while navigating away. Relaunch allowed remaining non-Maps checks and PDF generation. A successful live map was not verified in this run. This artifact is built and copied, but must not be presented as a clean ready-to-share QA sign-off until the Maps/ANR issue is resolved or explicitly accepted. No out-of-scope fix was made.
- Remaining external dependencies: four trained domain models plus metadata/vectors; approved assessment content/policy; approved Urdu health-sensitive wording; production Maps billing/key; production signing and iOS verification. Only an emulator was connected; physical-device readiness is not claimed.

Evidence: `refresh5-*.log` and ignored `.dart_tool/refresh5-qa/` screenshots/installed APK. Build 4 Desktop artifact remains historical and must not be used for this review.

## Latest APK refresh — 0.9.0+4, 2026-09-10

This update supersedes the artifact references below. The previous named build 3 APK was inspected before cleaning: its compiled Dart payload did not contain `screening_landing_summary.dart`, `Latest screening results`, or `Start New Screening`. Build 4 includes all three. No further Screening/UI or application logic changes were made during this refresh; only the pubspec build number changed.

- Artifact: `build/client-review/AutiSense-v0.9.0-Client-Review.apk` (221,114,545 bytes).
- SHA-256: `A3ED371750C8D1CB88E24BCC9D15DC8C02C17816DE7EEFC3745660003BC23AAF`.
- The fresh generated APK, named copy, and APK pulled back from the emulator installation have the same SHA-256. Android package metadata and Settings confirm version 0.9.0, build 4. Visible review name remains **AutiSense v0.9.0 Client Review**.
- Built from `lib/main.dart` with the existing ignored Maps key file and `config/client-review.json`; no key is reproduced here. Client review, Maps demo, disabled development ML/content, and unapproved assessment safeguards remain in effect. The native Maps test entry point is absent from the distributed Dart payload.
- `flutter clean` completed. `flutter pub get` passed after restoring the documented generated Windows plugin junctions; no machine-wide settings changed. `flutter analyze`: no issues. Full `flutter test`: **323 passed**. Separate conflicting-flags review safeguard test: **1 passed**. Screening result/notice fixtures rerun under review flags: **17 passed** (these overlap the full suite, not additional unique tests).
- Firestore security: **48 passed**, using the already-running isolated `demo-autism-care-rules` emulator at 127.0.0.1:8085. No live rules or account data changed. Maps JavaScript: **4 passed**. Native Android missing/invalid-key tests: **2 passed**; the normal review APK was built and installed afterward.
- Exact-APK emulator checks: branded splash, restored Home, latest Screening landing presentation, concise screening history, Settings with build number, live Lahore Referral map/results, and on-device PDF generation. The PDF was verified as a complete 422,165-byte PDF and rendered in Android's one-page print preview; no report was sent to another person or actually printed. No debug banner or fixture menu was shown.
- Current-version domain grids and Severe referral actions were verified with automated review-mode fixtures. The emulator account only has a historical `development-v1` screening; it was preserved and not reinterpreted, replaced, or supplemented with synthetic cloud health records. Thus current-version grid verification is automated fixture evidence, not a current-version cloud record demonstrated on the emulator.
- The historical result's Continue action was exercised in the exact installed APK: it opened Screening Summary directly, with unavailable ML/combined status and no facial/DL scan step. The existing history detail and summary wording were not modified.
- Startup limitation: this cold launch logged the existing bounded Firebase initialization timeout, then restored Home automatically without Retry input. Do not describe this run as timeout-free or as reliability sign-off.
- Only `emulator-5554` was connected. Physical-device readiness, external report delivery, production signing, and clinical validation are not claimed. Private screenshot/PDF evidence is under ignored `.dart_tool/refresh-qa/`; logs use `refresh-*.log`.

## Historical build 3 update

**Latest artifact update: v0.9.0+3, 2026-09-10.** The APK at the path below has been replaced with the bounded Firebase grace / one-attempt map-recovery build. SHA-256 `80B7C44E41113FA0FDFA435E35656D694A029779967439B040A16E3127FE16EB`. See FIRST_USE_RELIABILITY.md for 306 passing Flutter tests, 48 security tests, 4 JS tests, ten signed-in cold launches, and significant remaining fresh-install/native-device verification limits. The v0.9.0+2 execution details below are retained as historical evidence, not the latest artifact's hash/results. This remains a qualified review build, not clean reliability sign-off.

Build version **0.9.0+2**; prepared 2026-09-10. Questionnaire `autisense_screening_10x4_v1` (40 total, ten per domain). Android package remains `com.example.autism_care_app`; Firebase project remains `autism-care-app-a7c34`. The pre-review scaffold version 1.0.0+1 was changed to the requested pre-release label; Android build number increased to 2 for update installation.

## Build configuration

`config/client-review.json` explicitly selects `AUTISENSE_CLIENT_REVIEW=true`, demo Maps and disables development ML/content/assessment flags. Code additionally blocks those development health shortcuts in review mode even if conflicting flags are supplied. Default debug banner remains disabled. No mock provider or test route is installed.

Build uses the ignored local `.env.maps-demo.json` file; never paste its key into commands, documentation or source. Client-side credentials are extractable from APKs: the demo is not a production key-management solution. Firebase client configuration is project routing, not an admin credential. No service-account/admin secret is included.

Validated build command (run only after clean/get/analyze/tests):

```powershell
$env:DEBUG = ''
flutter build apk --debug --dart-define-from-file=.env.maps-demo.json --dart-define-from-file=config/client-review.json
```

Review artifact: `build/client-review/AutiSense-v0.9.0-Client-Review.apk`. Debug signing is acceptable for this review, not final production distribution. Copy is byte-for-byte verified against the freshly generated APK; build/test/install evidence is recorded below after execution.

## Available for client review

Firebase auth and child profiles; English authoritative 40-question questionnaire; autosave/resume; non-diagnostic project rubric; independent Severe-domain referral; intervention/progress; real Referral/Maps demo results and manual fallback; optional notification architecture; local PDF export; English/Urdu UI with documented limitations. These capabilities have automated audit coverage; actual device behavior is subject to the smoke/physical results below.

## Intentionally not active

**Facial/DL screening is not enabled in the client-review build.** The ML availability flow bypasses the historical facial placeholder and goes directly to the unavailable combined summary. The optional unfinished profile-photo button is hidden in review mode. No camera/photo-library permission, camera/image-picker/Firebase Storage dependency, capture/upload/face analytics implementation was found in active app source. No permission removal was necessary. No facial image storage/logging code exists; no remote user data was inspected or deleted to make that source-level conclusion.

Validated ML models are absent. No facial/DL ASD inference, fabricated confidence or normal 50/50 combined prediction exists. Future 50/50 configuration remains documentation/disabled policy only. Questionnaire completion and Severe referral are independent.

Automatic assessment phase progression and unapproved assessment submission remain disabled. Historical scores remain readable. Full Urdu questionnaire/PDF and health-sensitive content are not certified; current questionnaire/report text remains English with the existing Urdu-report notice.

## Client input and production blockers

- Four domain model binaries, exact input/output/version contracts, provider validation vectors and independent evaluation/approval evidence if ML is required. See AI_MODEL_READINESS.md; no clinical validation claimed.
- Approved assessment questions and unambiguous supervisor/client policy; no invented thresholds.
- Approved Urdu health-sensitive wording and reviewed report layout.
- Production Maps billing and restricted keys/backend arrangement; demo credentials are not production configuration.
- Final production signing credentials and release distribution review.
- Physical Android notification delivery/taps, PDF external viewing/share/save, lifecycle and permission checks in PHYSICAL_ANDROID_QA.md.
- iOS/macOS validation and required platform configuration.

AutiSense is a screening/support tool and does not provide a clinical diagnosis. This handoff is **client review, not production readiness**.

## Execution evidence

- `flutter clean`, `flutter pub get`, `flutter analyze`: completed; analyzer has no issues.
- Full `flutter test`: **304 passed**. Separate review-flag test with conflicting development flags: **1 passed**. Isolated Firestore emulator suite: **48 passed**, no live rule deployment.
- Fresh debug build succeeded (`assembleDebug`, 144.5 seconds); APK **208,279,950 bytes**. SHA-256 of original and handoff copy both `AA04D63C81E7384CAA9F7E5877F69497319271057520652B694FC6F63A3F78DA`.
- `adb install -r`: Success on emulator-5554, preserving account/child data. APK metadata confirms versionName 0.9.0, versionCode 2 and unchanged application ID. No camera/photo permissions appeared in the checked APK metadata.
- Launcher icon and native branded splash visually verified. Existing signed-in parent, child and completed 40/40 history restored; Home, Screening, Progress and Settings opened. No fresh credential login/logout was performed in this smoke pass.
- **Review issue: first post-install cold launch timed out.** Firebase initialization took **22,973 ms**, beyond the 20-second service deadline. Late completion recovered automatically without Retry; parent load 9,677 ms, child 1,582 ms. Second cold launch succeeded without timeout: Firebase 8,500 ms, auth restore 109 ms, parent 1,855 ms, child 2,459 ms. Startup code was not altered in this task. This recurrence requires investigation before calling startup consistently reliable.
- **Review issue: first map initialization timed out** at 18,113 ms and displayed a usable fallback/retry. After reopening the app/tab, map Ready arrived in **13,176 ms** and Google map tiles were visually verified. Current-build live Places search/directions/call were not repeated; earlier Maps QA remains separate evidence. Do not describe this smoke pass as uniformly clean.
- PDF generated from restored records; native Android share sheet opened with `AutiSense_Screening_Report_2026-09-10.pdf`. Private cache file confirmed at 422,296 bytes. No external app delivery, external PDF viewer or save destination was tested; report was not uploaded/shared to another account.
- No debug banner observed in visited screens. Client-review source bypasses facial placeholder and hides unfinished photo action; ML/DL remain unavailable and assessment/content safeguards remain active.
- Only emulator connected. Physical Android QA, actual notification receipt/taps, external PDF sharing/viewing and iOS/macOS checks remain pending. See PHYSICAL_ANDROID_QA.md.
- Local logs: client-review-validation.log, client-review-tests.log, client-review-flags.log, notification-review-security.log, client-review-build.log. Private emulator evidence is under ignored `.dart_tool/client-review-qa/`; do not include user-data screenshots in client handoff automatically.

The APK is built and available for review **with the two intermittent timeout issues above disclosed**. It is not a clean production-readiness sign-off.
