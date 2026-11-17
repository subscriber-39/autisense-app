# Build 13 routine and secure deletion

Version: 0.9.0+13. Scope revised by owner: routine fixes and reversible Spark archive. Permanent deletion stays disabled. See BUILD13_SPARK_ARCHIVE_AUDIT.md.

## Routine defect and correction

`Offered` was saved as an intermediate participation response. It correctly did
not satisfy `PersonalizedRoutine.canFinish`, but the final-response controls were
below long activity instructions. Parents had no prominent recording action.
Routine details now offer **Record participation** above the guidance, scrolling
directly to the form. Routine saves require Participated, Declined, Stopped early
or Skipped. The independent Activity Library can still save Offered. Watching a
video never counts as participation.

The day heading used the viewed day while the blue chip used the first unfinished
day. Chips now outline the viewed day; eligible viewed days use the primary tint.
Completed days remain green, days finished with skips remain amber and future
days remain neutral. The heading, date, assignments, receipt lookup and Finish
action use the same viewed day. Calendar date and next unfinished day are
separately labelled, with a recovery action to the unfinished day.

Activity saves capture child owner, cycle and day before navigation. Returning
from details reloads persisted receipts. Retry also reloads persisted state.
Existing store validation, assignment snapshots, original scheduled dates,
actual save timestamps, serialized writes and duplicate-completion safeguards
are preserved. No missing day is completed automatically.

## Firebase deployment gate

Verified project: `autism-care-app-a7c34`.
Existing export: `deleteChild`; codebase: `autisense-trusted`;
region: `us-central1`; runtime: Node.js 22.

Authenticated read-only preflight on 2026-11-17 returned:

- Billing enabled: **false**.
- Cloud Functions listing: HTTP 403, `SERVICE_DISABLED`.
- Required function-create/update/list, service-account actAs,
  rule-release-update and API-enable permissions: granted.
- Live rules differ only in the local deletion-tombstone checks, which block
  child writes/recreation and descendant access during/after deletion.

Production deployment and synthetic deletion verification have **not** passed.
No production child or parent data has been deleted. The client-review deletion
flag remains false. The rule change must be deployed together with the verified
deletion backend, not represented as already live.

Unknown/foreign child IDs now return uniform permission-denied without looking
up another parent's records. Completed own-child deletion journals still allow
safe repeated requests. The confirmation uses the requested permanent-deletion
wording. Existing local cleanup, retry journals and tombstones are preserved.

The owner subsequently prohibited Blaze upgrade and Cloud Functions deployment.
Do not request billing or deploy a paid backend. Reversible Archive Child is the
approved fallback; permanent Delete stays disabled. Only reviewed Firestore
rules may be deployed after security tests pass.

Cloud Functions billing requirement:
https://firebase.google.com/docs/functions/get-started

## Physical Android checklist (not yet verified)

Use disposable QA profiles; preserve real account data.

- [ ] Day 1 heading, selected outline, date and assigned activities agree.
- [ ] View Day 3 with Day 1 overdue: clear next-unfinished action; cannot bypass Day 1.
- [ ] Offered/unrecorded activity keeps Finish disabled with pending guidance.
- [ ] Open an activity, use Record participation and save each final response.
- [ ] All Participated enables Finish and produces green; skip/decline produces amber.
- [ ] One, two and multiple activities: every activity needs a final response.
- [ ] Double Finish tap does not duplicate counts.
- [ ] Force-stop/relaunch offline: receipts, colors and counts restore.
- [ ] Switching children never shares routine state.
- [ ] Future day can be viewed but not recorded/completed.
- [ ] 360/390/430 dp, large text, dark mode and Urdu RTL remain usable.
- [ ] Existing videos, screening, Severe referral, Maps and PDF remain usable.
- [ ] Cancel archive, archive a synthetic child, restore it from Settings; preserve
      records and unrelated children. Offline actions must report unconfirmed status.

Do not label permanent Delete operational. Complete Spark archive/rules and
final exact-APK verification before releasing the routine-fix APK.

## Build 13 verification

Analyzer: no issues. Flutter: 554. Firestore security: 67. Trusted backend
emulator: 9. Maps JS: 4. Android unique cases: 18 (routine/layout 7, new-process
restore 1, existing ensemble/PDF/video/Maps/legacy 9, native archive SDK 1).

Archive native QA caught an offline transaction/reconnect edge case. A bounded
server-only read now precedes the transaction. Repeat-run emulator fixtures
create a fresh anonymous QA account; the main signed-in parent is unaffected.
Debug Android cleartext access is restricted to emulator host 10.0.2.2 only;
release configuration is unchanged.

Complete changed-file inventory: `docs/verification/build13-qa.json`.
