# Phase 5 — interface and release readiness

## Subsequent client reconciliation

The supplied AutiSense logo/name, exact 10×4 questionnaire, project rubric, Severe referral override, 50/50 future configuration, and full selected navigation pill now supersede the original placeholder baseline below. See [CLIENT_RECONCILIATION_UPDATE.md](CLIENT_RECONCILIATION_UPDATE.md) for current behavior, assets, verification and deployment status. Earlier Phase 5 records are retained as history.

## Scope and status

September 9, 2026. This phase adds a cohesive blue wellness interface while preserving Firebase startup, authentication, parent/child ownership, screening history, support records, and model-loading paths. It does not claim clinical validation or store readiness. No production records were fabricated, private signing keys generated, or Phase 5 rules deployed.

## Visible changes

| Area | Updated experience |
| --- | --- |
| Shared interface | Inter typography, blue/teal tokens, soft gradient cards, consistent Lucide icons, rounded inputs, liquid-style pressed CTA, clear disabled/loading states |
| Home | Personal greeting, compact child card/selector, today's routine, responsive metrics, screening summary and quick actions |
| Navigation | Floating rounded five-tab navigation, theme-aware selection and adaptive labels at large text sizes |
| Onboarding and forms | Shared spacing, updated illustrations/icons, typography, focused fields and localized validation |
| Questionnaire/results | Accent question surface, visible progress/save feedback, shared actions, explicit clinical/development notices |
| Exercises/assessment | Day progress and activity cards, clear completion states and choice chips, versioned assessment content and comparison feedback |
| Progress/history | Four responsive metrics, cycle completion percentage, chart grid and numeric equivalents, milestone/day chips and private export |
| Referral | Shared cards, field labels and icons; existing manual search and unavailable-service fallback retained |
| Settings | Language and System/Light/Dark persistence, grouped reminder/privacy/account settings |
| PDF | Embedded fonts, blue headings, structured metrics, private footer/page numbers and visible disclaimer |

The visual specification is in [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md). Cards use gradients and light shadows rather than costly whole-screen blur. Button/route transitions respect reduced motion. Shared touch controls use at least 48 logical pixels; layout expands vertically and scrolls at large text sizes.

## Localization and accessibility

`flutter_localizations`, an ARB-backed custom delegate, and Intl provide English/Urdu direction, message templates, date/number helpers, and validation labels. English source strings are message IDs in this gettext-style equivalent; run `node tool/build_localizations.cjs` after editing the catalogs. Inter and Noto Sans Arabic are bundled locally with OFL licenses, so typography needs no network access.

Urdu is explicitly a development translation, with a persistent review banner. The catalog has 257 entries, including 66 explicit English fallbacks listed in `@@englishFallbackKeys`; clinical questionnaire text stays in English until approved translations are supplied. Full linguistic review, translated clinical content, full Urdu report layout, and physical-device screen-reader QA remain open. Do not remove the review notice merely because an RTL screenshot looks correct.

## Notification hardening

Refreshes re-read the device timezone, serialize scheduling, replace the daily reminder ID, respect denied OS permission, and cancel stale pending requests. Android boot/package-replacement receivers restore already scheduled native notifications. Logout cancels queued work; milestone/assessment/follow-up deduplication and per-owner preferences remain intact. Notification content remains general and omits child names and results.

Daily reminders still use today's server-confirmed unfinished activities. There is no background Firestore worker creating tomorrow's schedule, nor a guarantee after force-stop or manufacturer battery restrictions. Reboot restoration does not establish fresh cross-device completion state. Physical-device delivery, travel/DST, reboot and force-stop QA must be completed before promising background reliability. No exact-alarm, background-location, broad storage, or phone-state permission was added.

## Content, Maps and release configuration

`ReviewedContent` validates an optional versioned assessment/privacy/manual-progression bundle. All sections currently remain null. The fixed assessment adapter accepts ten ordered questions using the existing scale; other instruments require migration. Historical comparisons require matching versions. SRS threshold overlap remains **pending supervisor approval**; the user-authorized deterministic mapping is debug-only and never enables automatic progression. See [CONTENT_REQUIREMENTS.md](CONTENT_REQUIREMENTS.md) and [PHASE_4.md](PHASE_4.md).

Prepared Firestore rules permit a reviewed assessment version only through an administrator-published registry under the same owned child. Parents cannot write that registry. The existing Phase 4 live ruleset remains deployed. Exact rules and the explicit deployment command are in [FIRESTORE_RULES.md](FIRESTORE_RULES.md).

No Maps/Places key or proxy was supplied. Restricted platform-key injection and the existing authenticated proxy contract remain ready; manual search/fallback remains usable. Maps rendering and real Places results cannot be verified without those services. No secret key was embedded.

Release signing now requires environment-provided credentials and never falls back to a debug key. Development scoring/model fallback is guarded by `kDebugMode`; no model asset or facial-health inference was fabricated. The application ID stays unchanged to preserve Firebase registration and emulator data. Current launcher/splash branding is a placeholder pending owner-supplied assets. [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) includes Android signing, Firebase/rules, API restrictions, privacy, content/model, store handoff and exact iOS prerequisites.

## Files created

- `lib/core/design/`: colors, gradients, typography, spacing, radius, shadows, motion, page transitions.
- `lib/widgets/buttons/`: primary liquid, secondary and icon action buttons.
- `lib/widgets/cards/`: glass, section, metric and child profile cards.
- `lib/widgets/feedback/`: loading, empty and snackbar components.
- `lib/widgets/navigation/app_bottom_nav.dart`.
- `lib/core/l10n/app_localizations.dart`, generated `catalog.g.dart`, `lib/l10n/app_en.arb`, `app_ur.arb`.
- `tool/build_localizations.cjs`, `tool/complete_l10n_catalog.cjs`.
- `assets/fonts/Inter.ttf`, `NotoSansArabic.ttf`, and both OFL license files.
- `assets/support/reviewed_content.json`, `lib/support/services/reviewed_content_service.dart`.
- `test/phase_five_test.dart`.
- `PHASE_5.md`, `DESIGN_SYSTEM.md`, `UI_QA_CHECKLIST.md`, `RELEASE_CHECKLIST.md`.

## Files modified

- `pubspec.yaml` / `pubspec.lock`: localization/icon dependencies and font assets.
- `lib/app.dart`, `lib/core/theme/app_theme.dart`, `lib/state/app_state.dart`, Firebase bootstrap: locale/theme persistence and shared presentation.
- Existing onboarding/auth/child/home/shell/screening/history/results/progress/settings screens, shared form/button/card widgets, and support/referral screens: theme, text and icon adoption.
- Support controller, notification service, assessment service/screen and report service: reviewed content, permission/timezone robustness, record versions and PDF typography.
- AI configuration/inference and screening service: enforce debug-only development fallback.
- `android/app/src/main/AndroidManifest.xml`, `android/app/build.gradle.kts`: boot receiver, display name and release signing.
- `firestore.rules`, `FIRESTORE_RULES.md`, `tests/firestore/rules.test.mjs`: reviewed-version ownership validation and tests.
- `test/widget_test.dart`, `integration_test/phase_four_flow_test.dart`: adapt legacy UI assertions to actual language switching and metric cards.
- `CONTENT_REQUIREMENTS.md`: font status and reviewed-content contract.

## Packages added

- `flutter_localizations` (Flutter SDK).
- `intl` (`^0.20.2`, resolved 0.20.3).
- `lucide_icons_flutter` (`^3.1.19`).

Existing Firebase, notifications, Maps, TFLite and PDF integration packages remain in use.

## Verification

- `flutter pub get`: passed.
- `flutter analyze`: passed, no issues.
- `flutter test`: **112 passed**, including 15 Phase 5 tests for theme contrast/fonts, button states, reduced motion, loading semantics, persisted preferences, English/Urdu RTL at 360×800 and 1.6 text scaling, reviewed content validation, and notification permission/timezone/cancellation races.
- Firestore emulator suite: **36 passed**, including ownership and reviewed-assessment registry denial/approval cases. No live rules deployment.
- Debug APK built and installed with `adb install -r`; the existing signed-in parent, child and completed screening history restored. Native light/dark/Urdu settings and 360dp viewport with 1.6 text scale were exercised. Test configuration is restored after inspection.
- Final debug APK update and launch passed. The registration form and input focus/IME were inspected without saving a child. The final Urdu/dark 360dp screenshot showed wrapped text and accessible navigation without overflow. Emulator size/density, font scale (1.0), hardware-keyboard IME preference, English language and System theme were restored; the app was left on signed-in Home. No Flutter overflow, unhandled exception or Android fatal exception appeared in the inspected logs. Full docked-keyboard and screen-reader device QA remain checklist items.
- `flutter build apk --release`: passed (86.0 MB). `apksigner verify` reports the expected missing signature; this artifact is unsigned and cannot be distributed/installed as a signed release. Build output includes upstream Kotlin migration and Java 8 warnings; they did not fail compilation.
- Native PDF generation opened Android's share sheet with `autism-care-report.pdf`; canceled without sending. Referral displayed the missing-configuration fallback and a recoverable error after requesting location while permission remained denied. Notification permission remained denied; permission/timezone/deduplication behavior is covered by automated tests. Actual timed delivery/reboot is still a physical-device check.

The full legacy Phase 4 device test was not rerun against the user's signed-in emulator because its test runner can reinstall the application and clear authentication. Unit/widget and security fixtures do not write synthetic records to the live project. [UI_QA_CHECKLIST.md](UI_QA_CHECKLIST.md) records the remaining manual matrix; an unchecked item is not a passing test.

## External inputs and remaining blockers

Owner-approved logo/adaptive icon/splash/store art; reviewed Urdu/UI and clinical translations; approved exercise/video and assessment content; supervisor-reconciled thresholds and progression policy; final privacy/consent/deletion implementation; validated questionnaire model and its metadata; restricted Maps keys and deployed Places proxy; final organization application ID/signing credentials/store accounts; physical Android notification/reboot QA and macOS/iOS compilation, signing and device QA. These inputs are not substituted with invented clinical content or hidden development behavior.
