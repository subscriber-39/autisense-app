# AutiSense client reconciliation

## Authoritative baseline

The explicit client confirmation, “We should use 10 questions per domain instead of 15,” supersedes earlier 15/domain and 60-total plans. Current version: `autisense_screening_10x4_v1`, **40 questions**, ordered **Social, Speech, Cognitive, Motor**, **10 each**. Exact client English text and introductions are bundled in `lib/data/screening_questions.dart`; an independent source fixture in `test/fixtures/autisense_questionnaire_v1.json` verifies all wording and order. IDs are `social_01`…`social_10`, `speech_01`…`speech_10`, `cognitive_01`…`cognitive_10`, `motor_01`…`motor_10`. Persisted version plus question number identifies each item without changing historical answer schemas.

| Domain | Reverse items (Yes adds one risk point) |
| --- | --- |
| Social | 9 |
| Speech | 4, 7, 10 |
| Cognitive | 4, 5, 10 |
| Motor | 1, 3, 5, 7, 9 |

All other items add one risk point for No. Domain bands: **0–2 Low, 3–5 Mild, 6–7 Moderate, 8–10 Severe**. These are the **project screening rubric**, non-diagnostic and not clinically validated. Internal reverse notes are not displayed to parents. Domain cards show `/10`, and the total shows `/40`.

Any Severe domain routes to professional referral irrespective of the other scores. No averaging can downgrade this override. No new average-based overall Mild/Moderate policy was invented; non-Severe results retain individual domain bands and the normal progress destination.

## Session compatibility

New records use the new questionnaire version and retain `classifierVersion: unscored-v1`, null model score/severity, and the original child/parent/session paths. The project rubric is deterministically derived from complete version-matching answers, not saved as an ML prediction. Autosave, Back, resume, pending-write retry, duplicate completion protection and child ownership remain intact. Completion validates all 40 unique answers against the current text/domain definitions.

Legacy completed records remain immutable and render through their existing result path. Original placeholder definitions are retained in `legacy_screening_questions.dart` for legacy development-classifier compatibility. Incompatible drafts remain in history; opening one starts/resumes a separate current-version draft with an explanatory message, without copying answers or changing the old record. Historical PDF sections state their stored questionnaire version and preserve stored scores. Both actual supported historical/current versions have 40 items; no fictitious 60-item history migration is assumed.

The age baseline is 2 through 6 inclusive: second birthday through the day before the seventh birthday. The previous client/rules implementation excluded six-year-olds; both have been corrected.

## AI and fusion

`FutureFusionPolicy` records **0.50 questionnaire ML / 0.50 DL**, with `combinedAvailable: false`. It is configuration readiness, not a running two-signal engine. No facial/DL model, confidence, image collection/upload/storage or combined score was added. The safe unavailable/Skip flow remains. Questionnaire Severe routing is independent of model availability.

Current-version sessions cannot use the obsolete development-ML fallback even if its debug flag is supplied. Actual TFLite inference stays disabled without a binary, exact metadata, encoding, class order and validation vectors. Enabled metadata now requires bounded validation vectors; the interpreter verifies their expected outputs before processing a screening. The existing adapter is explicitly a `[1,40]` aggregate adapter. A future separate-domain model has **10 answers/domain**; its additional age/gender/history features, feature order and tensor contract must come from model-owner metadata, not guesses. See `AI_MODEL_REQUIREMENTS.md`.

## Branding and navigation

The supplied 1024×1024 JPEG is preserved at `assets/branding/autisense_source.jpeg`. `tool/prepare_branding.ps1` performs deterministic cropping and proportional scaling only. No logo redrawing/recoloring or institutional-logo substitution occurred.

- Full logo: `autisense_logo_full.png`, used in Flutter splash/startup, auth, onboarding, About and PDF header.
- Symbol crop: `autisense_mark.png` (heart, parents, child only).
- Opaque launcher artwork: `autisense_icon.png` and padded `autisense_adaptive.png`.
- Native full-logo canvas: `autisense_splash.png`, constrained to Android 12's central safe area.
- `flutter_launcher_icons.yaml` generates Android density/adaptive assets and opaque iOS icon sizes. `flutter_native_splash.yaml` generates Android/iOS launch assets. The supplied raster has an opaque light background; it is intentionally retained rather than synthesizing transparency.
- Product name: **AutiSense**; tagline: **Support. Screen, Guide.** Firebase project, Android application ID, iOS bundle identifier and database paths are unchanged.
- Navy `#1F4E6E`, action blue `#315EFB`, canvas `#F5F7FB`, primary text `#172033`, secondary text `#697386`, border `#E4E8F0`. Inter, Lucide, dark mode and Phase 5 shared components remain.
- The selected navigation background now surrounds a single column containing **both icon and label**, with 160 ms motion (zero under reduced motion), stable height across selections, five destinations, RTL and large-text behavior.

New packages are development tools only: `flutter_launcher_icons` 0.14.4 and `flutter_native_splash` 2.4.8. Native generators were run; no signing credentials were created.

## Localization and static audit

The brand name remains AutiSense in both catalogs. The 40 exact English questions and four intros have explicit Urdu review-required entries. No final Urdu clinical translation was invented. New rubric copy is also review-required where English fallback remains. Run `node tool/build_localizations.cjs` after catalog edits.

Active screening already had a 40-item structure; this update replaces its incompatible placeholder wording and scoring/version assumptions. No current screening uses `/15`, `/60`, 15-question domains, 60-question totals or 70/30 fusion. Remaining 15-day support cycles, 60 exercise fixtures, 15% assessment thresholds, animation sizes, timeouts and synthetic 70% model-confidence tests are unrelated and intentionally preserved. Earlier phase documentation remains historical and is superseded by this document for the client baseline.

## Verification and deployment

`flutter pub get` passed; development dependencies were resolved and both asset generators completed. `flutter analyze` passed with no issues; **140 Flutter tests passed**. The Firestore suite passed **40 tests**, including the new questionnaire, version immutability, completed-record retries and age-six boundaries.

Native in-memory QA completed questions **1 through 40**, captured all four domain boundaries, and displayed Social 9/10, Speech 7/10, Cognitive 7/10, Motor 5/10 and total 28/40 for the all-No fixture. The Severe action opened Referral. PDF generation opened Android sharing and Print preview, showing the supplied logo, version, domain scores and Severe note; nothing was sent or printed. The symbol-only launcher icon/name, auth, About, all five navigation destinations and dark/Urdu presentation were inspected. Initial Android 12 splash clipping was caught and its artwork reduced within the circular safe region for the final build. Native preview images/logs are local ignored QA artifacts, not production data.

The final normal `lib/main.dart` debug APK built successfully (90 seconds), installed with `adb install -r`, and launched with the existing signed-in parent and Test Child 1 restored. Startup logs confirm Firebase initialization completed before Auth/Firestore service creation, followed by the signed-in event, parent load and child snapshot. The corrected native splash was visually verified with its complete wordmark and tagline. Native Home at 360 logical pixels and 1.6 font scale retained the icon and selected label inside the same pill, with no overflow/error logged. Emulator resolution, density and font scale were restored afterward; the app remains on normal Home in English. iOS runtime remains unverified on Windows.

Rules differed from the previously verified Phase 5 release because the new questionnaire version and age-six contract were previously rejected. Necessary changes preserve ownership, validate ordered unique current answer numbers, lock questionnaire versions, and keep current model score fields null. Exact wording/domain/response validation is enforced by the application; Firestore is not proof that a modified client ran a valid rubric. The tested rules were deployed and read back exactly: ruleset `17fb34cc-1a27-4170-869a-90c23eaee93f`, SHA-256 `005e6d056a483d564eadd4e03e08838f96de9dd0029ee25293f7526d6fc2ec0f`.

`tool/client_preview.dart` is a debug-only in-memory native QA target and never initializes Firebase or writes synthetic screening answers to the live account. The normal `lib/main.dart` target is restored after preview checks. The user emulator is updated with `adb install -r`; no app-data clear/uninstall is used.

## Changed files

- Branding: `assets/branding/*`, `tool/prepare_branding.ps1`, `flutter_launcher_icons.yaml`, `flutter_native_splash.yaml`, generated Android density/adaptive/splash resources and iOS AppIcon/LaunchImage/LaunchScreen resources.
- Platform display/config: Android manifest; iOS Info.plist; visible Windows/Linux/macOS/web product/window names; `pubspec.yaml` and lockfile. Identifiers and Firebase configuration remain unchanged.
- Questionnaire/session: `lib/data/screening_questions.dart`, retained `legacy_screening_questions.dart`, question/session/child models, `screening_service.dart`, new `project_screening_rubric.dart`, AppState, questionnaire/navigation/result screens and new `project_rubric_screen.dart`.
- Interface: shared `brand_logo.dart`, Flutter splash/auth/onboarding/settings/startup, theme colors, `app_bottom_nav.dart`, combined-result copy, localization catalogs/generated delegate data, PDF report service.
- AI: metadata validation/vectors, TFLite preflight validation, current-version fallback gate, `future_fusion_policy.dart`, disabled model configuration.
- Security/tests: `firestore.rules`, canonical rules documentation, four new security cases; `client_reconciliation_test.dart`, exact source fixture, regression expectations, model-vector tests, navigation test selectors, native fixture preview target.
- Handoff: this document plus Phase 5, design, model/content requirements, UI QA and release checklist updates. Historical documentation remains intact.

## macOS/iOS handoff

On macOS: install the project's Flutter SDK and Xcode command-line tools; run `flutter pub get`, `dart run flutter_launcher_icons`, `dart run flutter_native_splash:create`, then `cd ios && pod install`. Open `ios/Runner.xcworkspace`, select the owning signing team while preserving the existing bundle ID/Firebase registration, and verify AppIcon/LaunchScreen membership. Run `flutter build ios --no-codesign` for compilation, then `flutter run -d <iOS-device-id>` with signing configured. Inspect light/dark cold launch, Home/auth branding, five selected pills, large text, Urdu RTL, permissions and PDF sharing. Windows generation is not iOS runtime verification.

## Remaining external inputs

Validated model binaries/contracts/vectors and model-owner approval; authoritative Urdu clinical translations; previously pending assessment-threshold reconciliation, reviewed support content/privacy/consent/account-deletion work; Maps keys/proxy and release signing/store credentials. The supplied current logo is now integrated; higher-resolution/vector exports would improve future large-format assets but are not required for this implementation. No clinical validation is claimed.
