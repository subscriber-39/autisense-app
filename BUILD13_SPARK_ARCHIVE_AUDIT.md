# Build 13 Spark child archive audit

Owner decision: keep `autism-care-app-a7c34` on Spark. Do not deploy Cloud
Functions, upgrade billing or introduce a paid backend.

## Permanent deletion: unavailable

The Firestore mobile SDK cannot list arbitrary subcollections or prove an
arbitrary descendant tree is empty. Deleting a document does not delete its
subcollections. A finite collection-name list cannot prove cleanup of unknown,
legacy or orphaned descendants. Rules intentionally deny client deletion of
completed screenings/results and immutable support records. They remain denied.

The trusted backend emulator fixtures include `unknown_future_records`, nested
results and follow-ups. Client root deletion cannot replace Admin recursive
deletion safely. No permanent Delete button is exposed.

Reference: https://firebase.google.com/docs/firestore/manage-data/delete-data

## Complete runtime source schema audit

Searched all Dart sources for collection/document construction, collection-group
access and Storage usage. Scope: `parents/{parent}/children/{child}`.

| Relative path | Content |
| --- | --- |
| `screening_sessions/{session}` | Draft/completed questionnaire, versions, scores |
| `screening_sessions/{session}/ml_results/questionnaire` | Saved ML/ensemble results |
| `exercise_cycles/{cycle}` | Intervention cycle metadata |
| `exercise_cycles/{cycle}/days/{day}` | Participation/completion records |
| `assessments/{cycle}` | Baseline/follow-up assessments |
| `notification_preferences/current` | Child preferences |
| `exercise_content/{content}` | Read-only reviewed phase/assessment content |
| `progress/*`, `questionnaires/*`, `participation/*`, `follow_ups/*`, `personalized_routines/*/follow_ups/*` | Legacy/future deletion-emulator fixtures; not written by current runtime |

Progress/charts derive from owned records. Personalized 15-day routine,
participation and focused follow-up are local and owner/child/cycle/day scoped.
Older planners/library receipts and profile photos are local. No Firebase
Storage or child cloud-file integration exists in runtime source. Parent
profiles and reserved deletion journals are outside the child tree; auth is
separate. No runtime child-linked collection-group or outside-child result/
progress writer was found. This cannot prove absence of historical unknown data.

## Reversible Archive Child fallback

- Home offers Archive Child, with explicit notice that nothing is deleted.
- Authenticated owner transaction changes only a boolean `archived` field.
- Online transaction and server readback confirm state; no offline queued archive.
- AppState separates active/archived profiles. Selection moves to another active
  child or the existing Add Child empty state.
- Settings → Archived children → Restore Child reverses the flag.
- No root, descendant, photo, routine, receipt, follow-up or parent is removed.
- Current versions restore archive visibility from snapshots after restart.
  Older versions may still display archived profiles; archive is not erasure.
- Regular profile saves merge and omit archive metadata. Rules deny removal of
  the flag or combined edits that silently change it. Explicit flag-only changes
  are permitted only to the owning parent. Cross-parent/anonymous access stays
  denied. Root/history deletion remains denied; existing tombstones remain.
- Unconfirmed actions offer retry without claiming deletion. Retrying the same
  desired archive flag is safe and reversible.

## Production boundary

Only reviewed Firestore rules may be deployed after emulator tests, followed by
exact live readback. No real production child is used in testing. Cloud Functions
deployment is prohibited by the updated owner instruction. Permanent erasure
requires a trusted backend or separately authorized verified administrative
process. Existing backend code/emulator tests are retained, not activated.

## Reviewed rule deployment

2026-11-17: 67 security tests passed. Only `firestore:rules` was deployed to
`autism-care-app-a7c34`; no function/API/billing deployment was performed.
Exact live/local SHA-256 after readback:
`af9e82bc73bd6c07848190edc8029768d3a7e3fd8674935bb21c9a1835f13646`.
Ruleset: `c523bb96-f156-4be8-8c1c-5f60a6be9640`.
Changes are the reviewed archive boolean/stale-write restrictions and retained
local deletion-tombstone protection. No global authenticated access or client
permanent-delete permission was added.
