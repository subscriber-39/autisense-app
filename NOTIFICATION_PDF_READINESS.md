# Notifications + PDF final audit — 2026-09-10

## Notifications

Implementation: `lib/support/services/notification_service.dart`, settings in `lib/support/widgets/notification_settings.dart`, lifecycle/ownership orchestration in `lib/support/widgets/support_scope.dart`. Android declarations are in `android/app/src/main/AndroidManifest.xml`.

- Optional daily unfinished-activity reminder (ID 1), assessment/reflection availability (2), activity milestones (3), and reflection follow-up (4). Follow-up requires a configured assessment policy; the current unapproved/default policy does not classify outcomes or produce this notification. No medical alerts or diagnostic claims are added.
- All preferences default off. Enabling requests notification permission; denial leaves the switch unenabled and explains system-settings recovery. Android 13+ uses `POST_NOTIFICATIONS`; the plugin returns a boolean and does not separately expose permanent denial. Repeated/permanent denial follows the same safe fallback. Permission revocation detected during refresh cancels schedules. iOS requests alert/badge/sound only on explicit enable; physical iOS behavior is not verified here.
- Timezones initialize from the device IANA zone and refresh after resume/data refresh; existing zone resolution handles aliases/fallback. Daily scheduling is a single notification for **today's known unfinished activities**, only before the selected time, within the existing 15-day cycle, and never from cached data. This is not a guaranteed repeating daily schedule while the app remains unopened.
- Fixed IDs replace notifications; time changes cancel ID 1 before replacement. Event preference keys deduplicate one-time reminders across app restarts. Boot/package-update receivers allow Android to restore pending schedules. `inexactAllowWhileIdle` is used; no exact-alarm permission is requested. Delivery timing can vary with OS restrictions.
- Notifications are refreshed asynchronously by SupportHost after data availability, not awaited by the startup gate. Errors from background refresh do not block startup; settings operations have visible failure text and bounded waits.
- **Fixed:** queued cancellation no longer gets skipped when a newer refresh changes the epoch. Ownership changes also clear all existing notifications before scheduling the new owner's reminders. The queue and epoch prevent stale queued work from superseding account/child cleanup. SupportHost cancels on account/child change and disposal. An already-dispatched native operation cannot be forcibly recalled mid-call; queued cancellation removes it afterward.
- Text is generic/supportive and uses the saved UI locale. No child name, severity, score, diagnosis or assessment outcome is included; payload is absent/empty. Owner/event identifiers are used only for local deduplication keys, not lock-screen content. No sensitive logs added.
- **Tap behavior:** there is no custom deep-link callback or child/session payload. Installed Android plugin source uses the package launch intent; tapping opens/resumes the app through its normal auth/session flow (or preserves the current screen when already open). It does not navigate directly to a child's record. Actual native cold/warm tap behavior remains a device check, not a simulated route-test claim.
- Tests cover grant/denial, disabled cancellation, schedule/time replacement, fixed IDs, timezone change, locale/privacy, logout races and account replacement. No notification-specific device integration test exists under `integration_test`; method-channel orchestration tests were run. No native rebuild was performed.

## PDF contents and accuracy

Implementation: `lib/support/services/report_service.dart`; export UI: `lib/screens/progress/progress_screen.dart`.

- Local branded AutiSense screening/activity summary with child display name, actual report-generation time, separate stored screening start/completion dates, questionnaire version, activity/assessment counts and disclaimers. Missing completion date now says **Not recorded**, rather than presenting the start date as completion.
- Current complete `autisense_screening_10x4_v1` sessions use stored answers to show Social, Speech, Cognitive and Motor each `/10`, and an intentional questionnaire total `/40`. Per-domain project-rubric bands remain unchanged. Any single Severe domain produces an explicit professional-referral recommendation irrespective of the other domains; four independent PDF cases cover it.
- Current output is explicitly a non-diagnostic project screening rubric, not a trained ML prediction. The report includes the screening/support disclaimer and does not claim a clinical diagnosis or treatment efficacy. No provider/specialist details are fabricated.
- Combined AI output explicitly says unavailable in this build. Empty result collections produce no confidence or fabricated ML/DL output. Actual historical result records, if supplied, retain their stored model labels/versions/confidence with provenance disclaimers; their presence does not activate ML or produce a combined score.
- **Fixed historical handling:** other questionnaire versions are not rescored with the current rubric and no longer receive a guessed `/40` answer/score denominator. Stored version, answer count, development result and raw stored score remain readable. Unknown denominator is omitted; historical records are never rewritten. Missing stored score says Not recorded.
- Assessment records retain their stored version, score and domain breakdown; no new improvement classification or automatic progression is added. Existing assessment-policy limitations remain unchanged.
- No current-session `/15`, `/60` or 70/30 fusion output is introduced. Domain labels now use initial capitals.

## Export, privacy and Urdu limitations

- ReportService generates bytes locally with bundled fonts/logo. No generated PDF upload to Firebase/cloud and no report-content logging exists. Export checks current account/child authorization before handing bytes to the platform; loading/generation/share failures are surfaced by the existing UI.
- Filename is now `AutiSense_Screening_Report_YYYY-MM-DD.pdf`, based on actual generation date, with no child name. A false platform share result now becomes a handled failure. Repeated exports were tested for valid PDF bytes and identical clean filename; stale authorization prevents sharing.
- **No built-in preview currently exists.** Export invokes the system share sheet directly. Opening in a PDF viewer and saving through a destination app remain device checks. This audit does not add a new preview feature or claim external delivery.
- Installed printing 5.15.0 Android code writes to app-private `cache/share`, overwrites same-date filenames, shares a FileProvider URI and requests `deleteOnExit`. This is cache storage, not a guaranteed immediate erasure policy; files may remain until process/OS cache cleanup. The app adds no persistent public copy. Native chooser invocation is not proof that an external app received/saved a report; some native IO errors are only logged by the plugin. Physical failure-path verification remains required.
- Urdu locale retains the existing clear English-report notice. Arabic-font/name support is not certification of full Urdu PDF layout, shaping or clinical wording. **Full Urdu PDF remains unapproved/uncertified.** No localization architecture or clinical translation changes were made.

## Validation and remaining device work

New widget checks exercise notification settings and the report/progress screen at 360dp, 2x text, English/Urdu RTL, light/dark, including scrolling; no overflow exceptions. Existing localization tests also run. Share tests use real generated PDF bytes and a mocked printing platform channel; they do not test an external share app. Native tensor/ML, Firebase and screening logic were not changed.

Before final device sign-off: verify Android 13+ grant/denial/repeated denial and settings recovery, actual lock-screen wording, inexact delivery under power restrictions, cold/warm notification taps with signed-in/out states, restart/reboot and timezone travel behavior, PDF opening/page layout, external save/share success/cancellation and failure behavior. No existing live account was cleared or switched for this audit. No APK rebuilt and no Firestore deployment.

Files changed: notification_service.dart, report_service.dart, test/phase_five_test.dart, test/client_reconciliation_test.dart; added test/notification_pdf_readiness_test.dart and this document. Paths for the two services are listed above.

`flutter analyze`: no issues found. `flutter test`: **303 passed** (13 new cases). Focused notification/PDF run: 29 passed. The existing historical-report assertion was updated to expect a stored raw score rather than the incorrect guessed denominator. Logs: `.dart_tool/notification-pdf-analyze.log`, `.dart_tool/notification-pdf-tests.log`, `.dart_tool/notification-pdf-focused.log`.
