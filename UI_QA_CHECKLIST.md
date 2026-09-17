# UI QA checklist

## AutiSense reconciliation additions

Verify the supplied symbol-only Android launcher/adaptive icon, full native/Flutter splash, auth/onboarding/About/PDF logo, and AutiSense name. Exercise all five selected pills: both icon and label must remain inside the highlighted surface in English/Urdu at large text sizes. Check exact domain intros, question 1/40 and 40/40, four `/10` results, `/40` total, each Severe override, retained historical records and separate current-version drafts. Do not create synthetic records in the live account; use the explicitly debug-only `tool/client_preview.dart` in-memory target for native questionnaire QA and restore `lib/main.dart` afterward.

Record device, OS, build, locale, theme, text scale and date for every run. Keep production credentials/child records out of screenshots shared outside the owner. Use a dedicated test emulator for integration tests; never use a runner that uninstalls the user's signed-in app.

## Screen checks

| Screen | Check |
| --- | --- |
| Startup/splash | Brand placeholder; loading deadline; explicit retry; signed-out onboarding and restored sign-in |
| Onboarding | Text wraps; Skip/Continue visible; language selector; narrow phone and 160–200% text |
| Authentication | Keyboard insets; password visibility label; validation; loading/disabled CTA; reset-password flow; no credential logging |
| Home | Greeting, selected child, child-switch sheet, routine card, metrics, quick actions, screening summary, disclaimer |
| Child registration | Validation, date picker, dropdowns, Back preserves values, successful save/select |
| Questionnaire | Domain/counter/progress; readable English clinical question in RTL; Yes/No and Back; save/retry; resume/history |
| Results | Unavailable model remains explicit; metadata secondary; development labels/disclaimer; no fabricated probability |
| Exercises | 15 days; lock text; domain/duration/video state; append-only completion; missing content; baseline and post-cycle availability |
| Assessment | 0–3 choices at large text; no clipping; stored version; zero baseline; pending policy; no automatic progression |
| Progress | Metric layout; readable light/dark chart axes; numeric history; milestones; selected-child scope; export |
| Referral | No startup GPS; denied/off location fallback; manual area input; absent Maps/Places state; no fake listings |
| Settings | Grouped profile/language/theme/reminder/privacy/about sections; version; logout cleanup |
| PDF | Local generation; title/metrics/history/disclaimer; English and mixed-script names; Android share sheet opens only after tap; cancel without sending |

## Cross-cutting matrix

- 320–360 dp width, typical 390–430 dp, wide/landscape; long names and multiline labels.
- Light, dark and system theme; change while app is open and after restart.
- English / Urdu RTL; explicit translation-review banner; dates/numbers; untranslated clinical text remains understandable.
- 100%, 160%, 200% text; minimum touch target; no horizontal overflow; scroll to every action with keyboard open.
- TalkBack/VoiceOver: control labels, selected states, focus order, numeric progress semantics and loading/errors. Automated semantics checks do not replace a screen-reader audit.
- OS reduced motion; button press, tab indicator and route transition remain usable without animation.
- Offline, slow response, permission denial, empty lists, invalid content and server-error retry.
- Notifications off, denial, time change, duplicate refresh, child switch, logout, timezone change, reboot and app update.
- Verify restored account/child/history after APK update. Do not clear app data to obtain a clean test unless using a dedicated disposable emulator.

## Automated coverage

Phase 5 tests cover theme contrast/fonts, button states, reduced motion, localization/RTL, preference persistence, small-screen large-text navigation, content approval contracts, notification denial/disable/time changes/logout races. Existing Phase 1–4 regression and Firestore tests remain required. These are behavior/layout assertions, not brittle pixel-perfect goldens.

See `PHASE_5.md` for the actual completed Android checks and remaining physical-device/iOS checks. Items in this checklist are not automatically claims of verification.
