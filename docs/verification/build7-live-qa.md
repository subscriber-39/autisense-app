# Build 7 signed-in Android QA — 2026-09-16

Environment: Pixel 7 Android emulator `emulator-5554`, normal `lib/main.dart`
debug app, version **0.9.0+7**, existing client-review flags and ignored Maps
configuration. No physical phone or iOS verification. No final named
client-review APK has been generated in this continuation.

## Data safety and first live screening

The user signed in manually. An explicitly synthetic QA child was created;
the pre-existing child's profile and historical screenings were not edited.
The QA profile is labelled as synthetic in its optional medical notes. Its
test records remain in this account; no partial deletion was attempted.

- Completed a new 40-answer screening through the normal UI using the supplied
  Social-Severe vector and the other three domains' Low vectors.
- Saved/exited at 10 answers, force-stopped and cold-launched the app, and resumed
  at question 11 with the same selected QA child.
- At 39 answers the landing screen still reported an incomplete screening;
  answering question 40 triggered the real four-model flow and confirmed save.
- Observed Social 8/10 Severe; Speech, Cognitive and Motor 0/10 Low. A single
  Severe domain showed Referral recommended and opened the Referral tab.
- Reopening the result loaded the saved result. No facial-scan step appeared.
- PDF generation produced a valid 422,269-byte PDF. Extracted text confirmed
  the four domain scores/classes, Questionnaire-based ML screening, the
  non-diagnostic disclaimer and Referral recommended. It contained none of the
  old Project screening rubric / no-trained-model / no-saved-AI wording.
  The Android share chooser was dismissed; nothing was sent externally.

## Live defect found and corrected

The initial completed-session snapshot could mount the landing summary before
the ML result write finished. Its cached Future then retained the initial null
result, leaving an outdated instruction to finish analysis despite a successful
save. Reopening the detail screen happened to refresh it.

The result controller now reports readiness to the authorized selected-child
AppState. A result revision invalidates the mounted landing summary's earlier
read and performs the existing bounded reload. Questionnaire content, model
features, scoring, Firebase rules and historical result interpretation did not
change for this correction.

Regression: `Mounted landing refreshes when result saves from another route`
in `test/build7_ml_test.dart`. It failed before the fix and passed afterward.
It checks the first return, displayed classes, one classifier invocation and
one saved result.

On the rebuilt APK, a second fresh 40-answer screening used the Motor-Severe
vector and the other three Low vectors. Real inference and confirmed save
completed in approximately 687 ms from the analysis-begin log to result-ready
(including save, not an isolated model benchmark). The detail screen showed
Motor 8/10 Severe and three 0/10 Low domains. After View Referral Options, the
first return to Screening displayed the correct four saved classes immediately,
without reopening the detail screen. The stale finish-analysis message was gone.
History contained exactly the two intentionally completed QA sessions. Reopening
the detail screen read the saved result instead of running inference again.

Files changed for this correction:

- `lib/state/app_state.dart`
- `lib/ai/services/ml_result_controller.dart`
- `lib/screens/screening/ml_result_screen.dart`
- `lib/screens/screening/screening_landing_summary.dart`
- `test/build7_ml_test.dart`

## Edit Child and rebuilt debug artifact

The QA child's name, DOB and gender were edited in the normal app. Gallery
selection added a non-person screenshot as the optional photo; a second
selection replaced it, and Remove photo removed it. Each operation was saved.
After installing the rebuilt debug APK with `adb install -r` and cold-launching,
the edited name, Sep 16, 2022 DOB, Female gender and removed-photo state restored.
The same earlier screening remained attached and its saved domain result was
visible on Screening. No app data was cleared or app uninstall performed here.

Switching to the pre-existing child did not show the synthetic QA profile. The
selection was returned to the QA child afterward; no screening was started and
no profile fields were edited on the pre-existing child.

The rebuilt APK manifest is versionName 0.9.0 / versionCode 7. Its signature
verifies and all four bundled model hashes match the supplied source binaries.
Artifact size and SHA-256 are recorded in `build7-debug-artifact.json`.

Observed rebuilt cold-launch timings: Firebase 3,911 ms; Auth 47 ms; parent
607 ms; children 876 ms; history 858 ms. Support and reviewed-content services
initialized after Home. No startup timeout occurred on this launch.

A final force-stop/cold launch restored the edited QA child, both completed
screenings and the Motor-Severe result. Opening View Full Result logged a saved
result read and readiness, with **no analysis-begin event** in the new process.
The final launch timings were Firebase 3,940 ms; Auth 94 ms; parent 723 ms;
children 1,315 ms; history 1,062 ms. Across this signed-in live QA continuation,
three intentional cold launches passed (draft resume, rebuilt APK, final saved
history); none hit the startup timeout. This is not a fresh ten-launch campaign.

**Normal-app flow validation is complete on this emulator.** Packaging the final
named client-review APK remains a separate step. The QA child and its two
explicitly synthetic screenings remain available for review in the signed-in
account.

## Validation evidence

- Latest analyzer: no issues (`build7-live-analyze.log`).
- Latest full Flutter suite: **384 passed** (`build7-live-flutter.log`).
- Latest explicit client-review configuration suite: **1 passed**
  (`build7-live-review.log`).
- Existing unchanged Build 7 security suite: **53 passed**.
- Existing unchanged Maps JavaScript suite: **4 passed**.
- Build 7 native suites: **19 passed**, including 4 authoritative domain tests
  covering all 16 vectors, 4 real application ML/Severe/persistence/PDF tests,
  4 exhaustive model compatibility tests, 1 full Edit Child photo workflow,
  2 native Maps tests and 4 normal/dark/large-text/Urdu UI fixtures.
- Security/Maps/native automated logs are the September 15 verification; they
  were not rerun for the September 16 landing-refresh correction. The full
  Flutter and review suites were rerun after that correction, followed by
  normal-app emulator QA. Model bytes and Firestore rules remain unchanged.
- The local rules SHA-256 still matches the deployed/read-back September 15
  evidence in `build7-rules-match.json`. No further rules deployment here.

The authoritative vectors verify the supplied technical model contract; they
do not establish clinical diagnostic accuracy. Facial/DL inference remains
disabled. Assessment content/policy approval, reviewed Urdu health wording,
production Maps credentials/billing, production signing and physical/iOS QA
remain separate dependencies. Delete Child stays omitted pending implementation
and approval of the recursive backend design.
