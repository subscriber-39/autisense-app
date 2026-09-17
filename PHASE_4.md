# Phase 4 implementation

## Scope and clinical status

Phase 1–3 authentication, parent/child structure, questionnaires, resume/history and ML result handling are preserved. Facial health inference remains absent. Real questionnaire ML remains unavailable without the separately documented model artifacts.

Phase 4 implements the support workflow and its native-service integration. No real video library, approved assessment instrument, final privacy policy or Places credentials/proxy were supplied. Default builds therefore do not fabricate therapeutic content or outcome classifications. **This is not a clinically validated or production-ready application.**

## Intervention and progress behavior

- Each cycle snapshots 15 days with 2–4 exercise items per day. The development provider supplies four labeled placeholder cards (one per requested domain); the reviewed-content provider reads an administrator-published, parent-owned child catalog. No videos are invented or uploaded.
- Default builds require reviewed exercise content. Demo cycles/completions and placeholder reflection submission require `--dart-define=ALLOW_DEVELOPMENT_CONTENT=true`.
- Day 1 is available immediately. Day N unlocks when day N−1 is fully completed **or** its scheduled civil date is reached. Merely selecting a future chip never unlocks it. Dates use a recorded IANA zone and civil-date arithmetic across daylight-saving transitions. Changing the device zone does not silently rewrite an existing cycle schedule.
- Per-exercise completion timestamps are stored once in a day map, keyed by exercise ID. The full child/cycle/day/exercise path is the stable completion identity. Immediate UI updates roll back if a write is not confirmed; retries are idempotent. Server rules preserve existing entries and permit at most one new completion per write.
- Cycle `currentDay` and completion state are derived from immutable dates and completion records rather than stored as a second, potentially inconsistent source of truth.
- Optional development baseline reflection is available on cycle 1, day 1, before any activity completion. It is immutable. Post-cycle reflection opens on day 16 or after day 15 is complete. It never uses a questionnaire ML score as the baseline.
- The reflection uses ten clearly labeled development questions, two per domain, on the requested 0–3 scale. Total is out of 30; each domain is out of 6. Answers/timestamps are persisted, while totals and comparisons are derived.
- Progress shows score trend, latest domain bars, exercise totals, reflection count, days since first screening, latest-cycle activity chips and milestones. Charts are lightweight Flutter drawing/widgets with accompanying numeric text, without another chart dependency.
- Streaks count fulfilled **eligible schedule dates**, not the number of videos or accelerated days clicked today. Unfinished today has a grace period; a missed past eligible date resets the current streak. Future completions do not inflate today's streak. Dates without any cycle are not missed eligible days. Overlapping cycle dates count once and require all scheduled items for that date. The 30-day milestone uses historical best streak, so an earned milestone is not lost after a later break.
- Milestones (First Assessment Complete, 10 Exercises Done, 30-Day Streak, Phase Upgraded) are deterministically derived; no duplicate milestone documents are created. Phase Upgraded will not be earned by the current same-phase-only strategy.

## Assessment ambiguity — pending supervisor approval

SRS wording supplied by the user: Improved means increase >=15%; Stable means within 15% of the previous score; No Improvement means decreased or change below 5%. These rules overlap. No production reconciliation is enabled.

Percentage delta = `(current - previous comparable assessment) / previous * 100`. The previous reflection must use the same question version. An absent or zero previous score gives an unavailable percentage; the UI explains why. The first post-cycle reflection can compare with the optional baseline.

The configuration file is disabled and marked **pending supervisor approval**. Only explicit development mode uses the user-authorized assumption: Improved >=+15%; Stable >=+5% and <+15%; No Improvement <+5%. This is **not SRS-confirmed or clinically validated**. The result UI labels the assumption. No automatic phase progression occurs. A manual next-cycle action in qualifying demo results keeps the same phase. Any clinical upgrade strategy still requires approval. See `CONTENT_REQUIREMENTS.md` before enabling any policy or publishing an approved instrument.

## Architecture and files

Created:

- `lib/support/models/support_models.dart`: exercise, immutable cycle, day completions, reflection, notification preferences and aggregate models; civil-date/zone helpers.
- `lib/support/services/exercise_content_service.dart`: reviewed Firestore catalog and explicit development content providers.
- `lib/support/services/support_repository.dart`: parent-owned queries, deterministic cycle creation, transactional completion and reflection saves.
- `lib/support/services/assessment_service.dart`: scoring, version-compatible comparisons, configurable outcome classifier and same-phase progression strategy.
- `lib/support/services/progress_service.dart`: streaks and deterministic milestones.
- `lib/support/services/notification_service.dart`: opt-in local reminders, permission requests, deduplicated events, cancellation and scheduling.
- `lib/support/services/referral_service.dart`: injectable location/Places interfaces, authenticated HTTPS proxy client and external-map/call links.
- `lib/support/services/report_service.dart`: report data model, local PDF generation and user-triggered system sharing.
- `lib/support/state/support_controller.dart`: bounded loading/write states, optimistic completion and retry.
- `lib/support/widgets/support_scope.dart`, `notification_settings.dart`: child-specific lifecycle and reminder preferences.
- `lib/support/screens/exercise_screen.dart`, `assessment_screen.dart`: day picker, video player, completion and baseline/post-cycle reflection UI.
- `assets/support/outcome_policy.json`: disabled policy with original SRS wording and documented development assumption.
- `test/phase_four_test.dart`, `test/phase_four_widget_test.dart`: domain, serialization, service, privacy and UI coverage.
- `integration_test/phase_four_flow_test.dart`: isolated Android device flow with memory repositories, 60 activity completions, baseline/post-cycle reflection and progress assertions; no Firebase writes.
- `test_driver/integration_test.dart`: integration-driver entry point for on-device verification without DDS.
- `PHASE_4.md`, `CONTENT_REQUIREMENTS.md`: implementation and remaining setup/content requirements.

Modified:

- `pubspec.yaml`, `pubspec.lock`, Flutter-generated native plugin registration: video, PDF/sharing, maps/location, local notifications, timezone, preferences, version metadata and HTTPS dependencies.
- `lib/state/app_state.dart`, `lib/services/firebase_bootstrap.dart`: support repository injection and time-zone database initialization, preserving Firebase initialization ordering.
- `lib/screens/navigation/app_shell.dart`: child-owned support scope across tabs.
- `lib/screens/home/home_screen.dart`: working Daily Exercises entry.
- `lib/screens/progress/progress_screen.dart`: real progress, screening history and report export.
- `lib/screens/referral/referral_screen.dart`: directory search, permission-denied/manual fallback, optional map, detail sheet, directions/call actions.
- `lib/screens/settings/settings_screen.dart`: profile entry, reminder settings, version, privacy draft, disclaimer and preserved logout/language preference.
- `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/example/autism_care_app/MainActivity.kt`: desugaring, narrow permissions, optional platform Maps key and availability channel.
- `ios/Runner/Info.plist`, `ios/Runner/AppDelegate.swift`: when-in-use location explanation, conditional Maps setup and notification delegate.
- `firestore.rules`, `FIRESTORE_RULES.md`, `tests/firestore/rules.test.mjs`: new isolated support rules and security regression tests.

## Firestore structure and security

All new records stay under `parents/{parentId}/children/{childId}`:

| Path | Purpose / write policy |
| --- | --- |
| exercise_content/phase-{level} | administrator-reviewed catalog; parent reads only |
| exercise_cycles/cycle-{number} | immutable 15-day plan, sequential identity, same-phase successor referencing previous reflection |
| exercise_cycles/{cycleId}/days/{1..15} | append-only map of exercise IDs to completion timestamps |
| assessments/baseline | optional first-day baseline before activity begins; immutable |
| assessments/{cycleId} | post-cycle reflection; immutable |
| notification_preferences/current | owned bounded toggles and reminder hour/minute |

No public top-level health collection, image, facial result or automatically uploaded PDF is introduced. Milestones are derived; fabricated client milestone documents remain denied. Prior ML-result security is unchanged.

Rules verify ownership, child/cycle existence, plan keys/cardinality, civil-time unlock intervals, day locks, exercise membership, append-only completion, reflection timing/scale and preference ranges. Validating every nested activity object at plan creation exceeded Firestore's evaluation budget; per-day cardinality is validated on the corresponding completion write. Full content validation is also performed by the reviewed catalog loader. Rules do not prove clinical content authenticity or an honest client; these are personal activity records, not clinical evidence. Future production server-controlled enrollment/content signatures may strengthen provenance.

Cycles store day-keyed maps rather than unsupported nested arrays. Stored timestamps are server-generated for cycle/reflection creation and completion events. Query/write deadlines prevent indefinite spinners; offline reads are labeled, and optimistic changes require server confirmation. New controllers replace old data on child selection, and disposed controllers cannot apply late reads.

Deploy only after tests and configured-project review:

```powershell
firebase deploy --only firestore:rules --project autism-care-app-a7c34
```

Published on September 9, 2026 to the confirmed project `autism-care-app-a7c34`. Live Rules API readback exactly matched the canonical file. Ruleset: `0df7a88f-95dc-489b-a469-10f25ccb6bdf`. All 35 local security tests passed before deployment, including the existing 26 Phase 1–3 checks. No production child records were created for these tests.

## Google Cloud / Maps / Places setup

No key is hardcoded in Dart. Maps stay unmounted when the native platform reports no configured key; manual external-map search works without an embedded key. A blank/missing Places endpoint shows a setup state.

1. In Google Cloud Console, select the intended project, link billing, and enable **Maps SDK for Android**, **Maps SDK for iOS** (when needed), and **Places API (New)**. Configure quotas/budget alerts.
2. Create separate restricted keys. Restrict Android to package `com.example.autism_care_app` plus the actual signing certificate SHA-1; restrict its API to Maps SDK for Android. Obtain signing details with `android/gradlew.bat signingReport`. Restrict the iOS key to the actual Runner bundle identifier and Maps SDK for iOS.
3. For Android builds, set `GOOGLE_MAPS_API_KEY` in the build process environment. Gradle injects it into `com.google.android.geo.API_KEY`; Dart receives only a boolean availability result over `autism_care/config`. Do not commit key values or put them in a Dart define.
4. On macOS, configure `GOOGLE_MAPS_API_KEY` as an Xcode build setting (prefer an untracked local xcconfig/CI secret). `Info.plist` substitutes it and AppDelegate conditionally calls `GMSServices.provideAPIKey`. Missing/unexpanded values keep the map unavailable.
5. Deploy an HTTPS Places proxy in your trusted backend. It must verify Firebase ID tokens for `autism-care-app-a7c34`, validate/rate-limit input, keep its Places server key in secret storage, call Nearby Search (New) for coordinates or Text Search (New) for city/area, request only necessary field masks, calculate distance when coordinates are supplied, and obey Google's attribution/caching terms. Do not log child identifiers or retain device coordinates unnecessarily. **The proxy client/contract is implemented; a hosted proxy and credentials are not supplied or deployed by this change.**
6. Build with `--dart-define=PLACES_PROXY_URL=https://your-approved-service.example/search`. This is a public endpoint address, not an API key. The client sends Firebase bearer authorization plus JSON `area`, `specialty`, `radiusKm`, `minimumRating`, and optional `latitude`/`longitude`. Response contract: `{ "places": [{ "placeId", "name", "specialty", "address", "phone": null|string, "lat": number, "lng": number, "rating": null|number, "distanceKm": null|number }] }`.
7. Verify configured-map rendering, directory attribution/details, denied/off location, manual area search, distance/rating behavior and billing quotas on real devices. A present but invalid/restricted key still requires operator correction; list/external directions remain available.

Location is requested only after **Use current location** on Referral. Denial/off/timeout keeps manual search usable. Directory listings use “Nearby specialists” and are not medically endorsed. External map searches/directions and telephone actions happen only after the corresponding tap.

Official setup references: [Flutter Maps configuration](https://developers.google.com/maps/flutter-package/config), [Nearby Search (New)](https://developers.google.com/maps/documentation/places/web-service/nearby-search), [API key restrictions](https://developers.google.com/maps/api-security-best-practices).

## Notifications

All four types default off. Settings requests notification permission only when the user enables a type; denial is explained and does not trap the user. Default daily time is 19:00 local, configurable per selected child. Generic notification text does not expose a child's name or health result. Android uses inexact scheduling without exact-alarm permission; no storage or background-location permission is added.

The merged-manifest audit found that transitive LiteRT GPU metadata implied old storage/phone-state permissions. Explicit manifest-merger removals exclude `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE` and `READ_PHONE_STATE`; bundled model assets and private PDF sharing do not use them.

Only **today's** known, server-confirmed, incomplete exercise day is scheduled. Completing it, changing the child, disabling the preference or logging out cancels/re-evaluates scheduling. There is no unconditional repeating 19:00 notification. Assessment/milestone/follow-up notices are evaluated when refreshed and deduplicated locally per owner/child/event. No Improvement notices require an enabled outcome policy; default pending policy produces none.

Limitations: the OS cannot evaluate Firestore conditions at delivery time. Completion on another device while this app stays closed may leave a previously scheduled generic reminder stale until refresh. Tomorrow's reminder is not scheduled without a fresh eligibility check. Background synchronization, cross-device cancellation, reboot/force-stop behavior and deduplication after reinstall require production hardening. The current foreground/resume design favors avoiding misleading unconditional reminders over claiming background guarantees it does not have.

## PDF and privacy

The user-triggered report contains the selected child's name, screening dates/status and available saved questionnaire results with development/confidence disclaimers, reflection totals/domains, exercise totals, streak and milestones. It excludes raw answers, internal Firebase identifiers and facial analysis. Generation is local with `pdf`; `printing` opens the OS share sheet. No report is uploaded to Firebase. Temporary sharing files may be managed by the platform/package. Sharing is rechecked against the active owner/child before opening the share sheet; generation/fetch failures show Retry guidance.

The current PDF uses standard built-in fonts. Full multilingual/Urdu typography needs licensed font assets and device QA before production. The language preference remains the existing session preference; approved translations are still pending.

Account deletion is intentionally not exposed: a complete design needs recent reauthentication, an authenticated backend job, recursive cleanup of every owned subcollection/storage item, progress/retry/audit handling, cache/notification cleanup and Auth deletion only after data cleanup succeeds. A partial client delete would leave child health records orphaned.

## Verification and remaining work

Verified September 9, 2026:

| Check | Result |
| --- | --- |
| `flutter pub get` | Completed |
| `flutter analyze` | No issues |
| `flutter test` | 97 passed (including 32 new Phase 4 tests) |
| Firestore emulator suite | 35 passed (9 new Phase 4 tests, 26 existing tests) |
| Android integration driver | 1 end-to-end scenario passed, plus harness teardown; 60 completions, 10/30 baseline, 20/30 follow-up, development Improved label, no automatic progression and progress dashboard |
| Android default debug build | Passed; installed on `emulator-5554` |
| Default Firebase startup | Initialization completed; signed-out onboarding/auth rendered; user signed in again and the existing child plus completed 40/40 screening loaded from the server |
| Default intervention entry | Missing reviewed content produced a visible `Exercise content is not installed` state without creating a placeholder cycle |
| Notification permission | Native prompt shown only on opt-in; denial displayed a message and left preferences off |
| Location permission/fallback | Native prompt shown only after tapping location; a controlled Android denied-permission state produced `Location permission was not granted. Enter a city or area instead.` Manual-search UI remained usable. Test-only fixed-denial flags were removed afterwards; location and notification permissions were left off |
| PDF sharing | Existing child's report generated locally; Android share sheet displayed `autism-care-report.pdf`; dismissed without sending |
| Merged Android permissions | No external-storage, phone-state, exact-alarm or background-location permission |
| Live Firestore rules | Published and exact readback confirmed |

The first native test exposed an invalid progress-bar accessibility value (`4 of 6` where Flutter requires numeric progress); this was corrected before the passing device run. The native integration tooling's earlier cleanup/reinstall cleared the emulator's local Auth session. Tests used memory stores and did not delete cloud records. The normal build was restored, the user signed in again, and the existing child/history were verified. Future device runs should use a dedicated test emulator or the documented `--keep-app-running` driver command to preserve the installed app's data.

```powershell
flutter pub get
flutter analyze
flutter test
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/phase_four_flow_test.dart -d emulator-5554 --no-dds --keep-app-running --dart-define=ALLOW_DEVELOPMENT_CONTENT=true
firebase emulators:exec --only firestore --project demo-autism-care-rules "npm --prefix tests/firestore test"
flutter build apk --debug
```

Domain tests cover scheduling, day locks, DST boundaries, completion idempotency/rollback, streaks, assessment totals/domains, zero/missing baselines, development threshold boundaries, pending policy, progression, reminders, PDF bytes/disclaimers and referral fallback. Widget tests cover location denial/manual search, map unavailable state, exercise completion/locking and reflection results. The Phase 1–3 regression suite remains part of the full run. Security tests use only a local demo Firestore project, not production child data.

The device integration test uses the explicit development assumption and memory stores. Rebuild/install the normal `flutter build apk --debug` artifact afterwards so the installed application uses Firebase and the disabled default outcome policy.

Development content and assumed thresholds also require `kDebugMode`; the Dart define cannot enable them in profile/release builds. The integration-driver command avoids this workstation's DDS attachment failure and the current Flutter test runner's custom golden-stream error when DDS is disabled.

iOS code/configuration is maintained, but building and runtime verification require macOS + Xcode, CocoaPods/package-native dependencies, signing and testing the actual deployment target. No iOS runtime verification is claimed on Windows.

Recommended Phase 5: reviewed clinical/content onboarding; validated and calibrated questionnaire model integration; backend-verified content/enrollment and outcome-policy versioning; authenticated Places proxy deployment; localization/fonts/accessibility; notification background/cross-device design; pagination and large-history reporting; complete account deletion/retention/consent workflows; real-device iOS/Android permission, offline, lifecycle and load testing; App Check and backend abuse controls; release signing, monitoring and incident recovery.


Assessment safety audit update (2026-09-10): ALLOW_DEVELOPMENT_CONTENT alone no longer enables example outcome thresholds. They require a debug build plus AUTISENSE_ASSESSMENT_MODE=development and ALLOW_DEVELOPMENT_ASSESSMENT_THRESHOLDS=true. Client-review is the default mode; examples remain unapproved and automatic advancement remains disabled. See [ASSESSMENT_POLICY_STATUS.md](ASSESSMENT_POLICY_STATUS.md) for the current authoritative configuration and approval requirements.
