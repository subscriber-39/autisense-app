# Child deletion design — not deployed

Status: Delete Child is omitted. Current client rules deny child/subtree deletes.
There is no approved recursive deletion backend in this project. Do not delete
only the child document or imply successful erasure after a partial operation.

## Actual owned schema

Root: `parents/{authenticatedUid}/children/{childId}`.

| Descendant | Contents to remove |
| --- | --- |
| `screening_sessions/{sessionId}` | Answers, status, questionnaire version and history |
| `screening_sessions/{sessionId}/ml_results/{resultId}` | Saved historical and new model results |
| `exercise_content/{contentId}` | Child-scoped installed exercise content |
| `exercise_cycles/{cycleId}` | Intervention cycle state |
| `exercise_cycles/{cycleId}/days/{dayId}` | Exercise/day completions |
| `assessments/{cycleId}` | Assessment scores/history |
| `notification_preferences/current` | Child notification settings |

Progress charts and milestones derive from cycles/days/assessments; there is no
separate progress collection in the current repository. Include any future
descendants through recursive traversal, including orphaned subcollections.
Keep the parent document and all other children untouched.

Local photos are private normalized PNG files keyed by SHA-256 of parent and
child IDs (`LocalChildPhotos`), not Firebase Storage objects. Scheduled local
notifications and in-memory selection/history must also be cleared for this child.

## Proposed server workflow requiring implementation and approval

1. A callable `requestChildDeletion({childId})` derives the parent UID solely
   from Firebase Authentication. Require App Check, recent authentication,
   explicit UI confirmation, bounded identifiers without slashes, rate limits,
   and an ownership check. Never accept a caller-supplied path or parent UID.
2. A transaction creates an idempotent job at
   `parents/{uid}/child_deletion_jobs/{childId}`, outside the deleted subtree.
   Client writes to jobs are forbidden; only the owner can read status. Missing
   roots require an existing owned job before retrying orphan cleanup.
3. Before accepting deletion requests, deploy and test rules that reject every
   child/subtree write and recreation while a job/tombstone exists. Audit Admin
   writers for the same freeze. This prevents offline writes recreating data.
4. A private queued worker, invoked only by its service account, obtains a job
   lease and performs supported Admin recursive deletion under the server-derived
   child path. Traverse all descendants, not a hardcoded list alone. Bound task
   duration, checkpoint/retry failures, and keep the job outside the subtree.
   Use a dedicated least-privilege service identity; Admin bypasses client rules,
   so server ownership/path validation is mandatory.
5. Verify there are no remaining descendant documents or child root before
   marking the job complete. A retry must be harmless; partial failure must stay
   pending/retryable. Retain a minimal tombstone so old offline clients cannot
   recreate this child ID. Do not log names, health answers or authentication data.
6. The client shows success only after confirmed server completion. Under the
   same authenticated owner, remove the local photo, cancel child notifications,
   drop cached child records and select another child safely. Reconcile on the
   next launch if the app closed during deletion. Other offline devices can only
   remove their local files once they reconnect; downloaded/shared PDFs cannot
   be remotely erased. State those limits accurately in the approved policy.

This adapts Firebase's documented server-side recursive deletion approach; a
document delete does not delete subcollections, and collection deletion is not
atomic. [Firebase callable deletion guidance](https://firebase.google.com/docs/firestore/solutions/delete-collections).

## Required acceptance gates

Emulator tests must cover unauthenticated calls, parent A attacking B, invalid
paths, forged jobs, every collection above, orphan descendants, >500 documents,
retries after partial failure, duplicate requests, concurrent/queued offline
writes, preservation of the parent and sibling children, and correct completion
status. Device tests must cover photo and notification cleanup, restart, logout
mid-operation, and a second offline device. Approve retention/backup handling,
billing/IAM, deployment and confirmation wording before exposing Delete Child.

No backend, deletion job rules, delete button, or destructive deployment was
added by Build 7. The ML-provenance rules change is separate from this design.
