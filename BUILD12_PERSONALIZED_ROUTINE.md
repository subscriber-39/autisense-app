# AutiSense Build 12 — personalized supportive routine

Source version: 0.9.0+12. Branch remains final-client-review-ensemble-videos.
Build 11 APK is preserved; prior uncommitted source was backed up under ignored
build/qa/build11-source-snapshot.zip before implementation. No commit/push or
production deployment is part of this delivery.

## Baseline decision and matching

The owner explicitly confirmed **latest eligible completed full screening** for each
NEW cycle, resolving the FIRST/latest wording conflict in the request. Eligibility
requires matching parent and child, the current questionnaire version, 40 unique
canonical questions, exact domain/wording and a completion timestamp. This uses the
latest eligible record available in the loaded history, including its offline cache;
it cannot discover a newer record not yet synchronized from another device.

The original full screening and ensemble result are never modified. Each routine
freezes all 40 original question IDs, wording, raw Yes/No responses, concern-response
metadata, baseline session/version, selected activity IDs and 15 dated assignments.
Snapshots are deeply immutable and checked by hash on restore. Active assignments
are not regenerated after a new screening, restart, widget rebuild or child switch.

Concern matching uses ScreeningQuestions.all.riskResponse, with no new scoring or
model encoding: normal No / reverse Yes. The exact Q-to-activity mapping uses the
existing domain-local question ID and catalog ID. No domain severity shortcut is
used. Motor Q5 and Speech Q10 are observation/professional-review-only based on the
existing supplied guidance; they are not repeated as exercises. Skill loss, pain
and repeated falls warrant prompt assessment regardless of day. Harmless stimming
must not be forcibly suppressed. Existing written precautions are unchanged.

The deterministic assignment policy is answer-linked-support-v1:

- Up to 15 eligible topics: rotate one activity per day, repeating only selected
  topics when necessary. Consecutive days differ whenever more than one topic exists.
- More than 15 topics: distribute ordered topics by index modulo 15, covering every
  eligible topic, with at most three per day for this catalog.
- Exactly 15 local civil calendar-date entries; no claimed treatment dose, invented
  duration, new exercise or automatic assessment/phase progression.
- No eligible activities: no routine file is created; explain the situation and
  keep the separate Activity Library/referral options available.

## Participation and day states

All 15 days may be viewed, including written guidance/videos. Recording requires
that day's saved calendar date to have arrived and the preceding day to be closed.
Saved calendar assignments do not move when timezone/date settings change. Device
clock dates are not authoritative clinical or anti-fraud evidence.

Opening or watching a video does not create completion. Parents explicitly save
Participated / Declined / Stopped early / Skipped / Offered and optional comfort/
notes. Offered remains unresolved. Finish Day and Continue is enabled only when
all assigned activities have an explicit resolved status.

All Participated -> completed (green/check). Any decline/stop/skip -> Finished with
skips (amber). Current unfinished day -> primary blue; upcoming -> neutral. Colors
indicate participation, never clinical improvement. Parents can safely continue
with declines/skips without forcing an activity. Finishing returns to the next day.

Receipts identify parent, child, cycle, day, activity and timestamp. Counts include
only unique Participated receipts with a completion timestamp, excluding skips.
Duplicate saves/Finish taps do not double-count; the original confirmation timestamp
is retained. Finished days and saved follow-ups are immutable. New routine saves use
inline confirmation so a previous snackbar cannot cover the next day's Save button.

Home/Progress display these confirmations alongside existing cloud-program counts;
older independent library records are retained rather than reinterpreted as new
cycle completions. Build 11 parent-selected routine files remain separate/read-only.

## App-open streak

Streak is signed-in-parent engagement, independent of children and activity/day
completion. Authenticated restore and foreground resume record once per local civil
date in a parent-hashed file. Consecutive dates increment; a gap resets to one on
the next valid open. Repeated/backward dates and backward UTC clock movement do not
award another day. Civil-date arithmetic avoids DST 23/25-hour errors. Timezone
travel follows local dates conservatively; no claim of tamper-proof server time.
Home/Progress use the app-open streak. The visible 30-day streak milestone also uses
app-open engagement, rather than silently mixing earlier activity streaks.

## Focused follow-up

After all 15 days close and the saved Day 15 date is reached, offer Review Your
Child's Progress. The card continues to offer the follow-up/review after restart.
Only the unique original questions associated with the selected activity topics
are asked, with exact stored wording/IDs and Yes/No responses. Baseline responses
remain unchanged. A separate versioned follow-up record stores the subset, notes,
completion timestamp and baseline/cycle ownership.

The summary shows activities confirmed, questions reviewed and responses changed/
unchanged, plus original/current answers. Direction is described only against the
questionnaire-defined concern response. There are no clinical improvement classes,
percent efficacy claims, full-domain scores or ensemble calls on a partial set.
A separate explicit full-40-question action remains available. Persistent concerns
show the requested pediatrician/developmental-specialist guidance and link to the
existing Referral screen. Assessment may be sought at any time; Severe -> Referral
in the original full-screening flow is unchanged.

## Storage, privacy and deletion

Routine snapshots, receipts, follow-ups and engagement are device-local, private
files. There is no application cross-device synchronization. Uninstall/data clearing
can remove them. Historical Firebase records are not migrated or reinterpreted.

Reuse the Build 11 authenticated owner-scoped recursive delete function. Emulator
fixtures now include follow-up/personalized/progress descendants. Current-device
cleanup also removes the new routine/follow-up/receipt file after confirmed server
completion. A persistent local deletion marker plus queued-write checks prevents
late routine writes resurrecting a deleted child's local file. The parent's app-open
streak/account and other children's files remain intact.

**Production deletion has NOT been authorized, deployed or verified.** Both server
and client enablement remain gated; client-review configuration explicitly keeps
AUTISENSE_CHILD_DELETION_ENABLED=false. The trash/confirmation implementation is
present and tested, but the production APK does not expose an unusable destructive
control. No live parent/child was deleted for QA.

Exact remaining gate: owner approval to deploy the paired reviewed function and
rules, configure its server enablement, verify Node 22 production runtime and
ownership/idempotency with approved disposable fixtures, read back live rules,
then issue and verify a separately enabled build. Do not enable only the client.
See FIFTEEN_DAY_AND_DELETION_FIX.md for the reviewed deployment command. No deployment
command was executed in Build 12.

## Verification and delivery

Always use --no-uninstall for Android integration tests. Fixtures use a synthetic
parent namespace, controlled dates and private files; production dates and saved
screenings are not altered to fast-forward the 15-day test.

Counts, exact APK hashes, signed/install verification and final limitations are
recorded in docs/verification/build12-*.json and CLIENT_REVIEW_HANDOFF.md after all
release gates complete. Physical-device QA is separate and is not claimed here.

## Final verified delivery

- Analyzer: no issues. Flutter: 532 passed (53 matching/storage/streak unit cases
  plus 7 dedicated responsive/comparison widget cases are included in this total).
- Android: 17 passed: 7 new routine/layout cases, 1 offline process restart, 4 real
  ensemble/Severe/persistence/PDF cases, 2 video/participation, 2 Maps fallback,
  and 1 historical read-only routine case.
- Firestore security: 62 passed. Trusted deletion emulator: 9 passed. Maps JS: 4 passed.
- The final day-color test also explicitly browses Day 15: upcoming remains neutral,
  while the actual unfinished day stays blue, including large text and Urdu RTL.
- The existing rules completion fixture now uses acknowledged server timestamps,
  matching SupportRepository.complete, instead of relying on host/emulator clock
  alignment. Invalid ownership, time, append-only and duplicate checks remain.
- Exact named APK installed. Signed-in Home/child restored; automatic Day 1 routine,
  no manual chooser, neutral/read-only future day, video-without-false-completion,
  child-switch isolation, same-day 1-day streak and force-stop resume verified.
- PDF generation opened the Android share sheet; it was cancelled without sending
  the report. Real Maps demo tiles loaded through the unchanged lazy map UI.
- All 40 catalog entries, 18 videos and four ensemble hashes match the existing
  assets. No full screening/model result was fabricated or intentionally changed.
- Manual QA created one local routine for the selected existing QA child. All
  15-day completion/follow-up fast-forward checks used isolated synthetic data.
- Signature valid (existing debug/client-review signer). Generated, project,
  Desktop and pulled installed APK hashes match. Build 11 APK preserved.
- Physical-device QA was not performed; no production deletion was deployed/tested.

Version: **0.9.0+12**.

Project APK: `C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build12-Personalized15Day.apk`

Desktop APK: `C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build12-Personalized15Day.apk`

Size: 475363948 bytes.

SHA-256: `a350d1ae041bb8e2d109297fe297c87e65ad723586a9511574943d178118a79b`

Delete Child remains the exact functional blocker: explicit owner authorization
for paired function/rules deployment, controlled production ownership/retry and
Node 22 runtime verification, then a separately enabled/verified build. The APK
keeps the destructive action hidden. All safe local implementation is complete.

## Build 12 files

- lib/support/services/personalized_activity_routine.dart
- lib/support/services/app_open_streak.dart
- lib/support/screens/personalized_routine_screen.dart
- lib/support/screens/parent_activity_planner_screen.dart (read-only archive)
- lib/support/screens/client_activity_library.dart (scoped participation callbacks)
- lib/support/screens/exercise_screen.dart
- lib/state/app_state.dart
- lib/screens/navigation/app_shell.dart
- lib/screens/home/home_screen.dart
- lib/screens/progress/progress_screen.dart
- lib/services/child_local_cleanup.dart
- lib/widgets/delete_child_action.dart
- pubspec.yaml
- test/personalized_fixture.dart, personalized_routine_test.dart,
  personalized_routine_widget_test.dart, child_local_cleanup_test.dart
- integration_test/personalized_routine_native_test.dart,
  build12_regression_native_test.dart, parent_planner_native_test.dart
- functions/test/deletion.test.cjs (extra follow-up/progress descendants)
- tests/firestore/rules.test.mjs (stable valid-write timestamp fixture)
- BUILD12_PERSONALIZED_ROUTINE.md, CLIENT_REVIEW_HANDOFF.md,
  docs/verification/build12-artifact.json, build12-qa.json

Earlier uncommitted Build 9/10/11 changes were preserved, not reset. No new product
model assets, questionnaire changes, inference changes, authentication rewrite,
Maps architecture, PDF formatting or Firestore rule changes were needed in Build 12.
The pending Build 11 deletion rules/functions remain local and gated.
