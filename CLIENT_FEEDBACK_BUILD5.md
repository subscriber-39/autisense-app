# Client feedback implementation — Build 5

## Scope and artifact handling

Version is `0.9.0+5`. The named client-review APK and Desktop Build 4 APK remain untouched; this work produces only the normal debug APK for QA. No scoring, questionnaire/version, Severe rubric, Firestore ownership rules, Maps search behavior, startup timing policy, activity progression, or stored screening history was changed.

## Parent-facing changes

- DOB uses locale-aware `DateFormat.yMMMd`: for example **Sep 11, 2023**. English and Urdu render the year; stored DOB, date picker and age calculations are unchanged. Eligibility is from the second birthday through age six, excluding the seventh birthday.
- Settings About now says: “AutiSense is a screening and support app designed to help parents and caregivers understand developmental behaviors, follow guided activities, track progress, and explore referral options.” Then: “AutiSense is a support and screening tool and does not provide a medical diagnosis.”
- Privacy explains account records, optional local photos, opt-in location and report sharing in plain language. Account deletion is described as currently unavailable, without a server implementation explanation.
- Removed normal parent-facing Phase 5, Firebase/Firestore/cache explanations, review-mode implementation copy, model installation/confidence/version details and development-result labels. Retry/error states remain visible with plain-language guidance. Startup log diagnostics are retained; only displayed error wording changed. Urdu's English-question notice remains accurate without developer terminology.
- Current result title is **Screening results**, followed by Social, Speech, Cognitive, Motor classifications and unchanged scores. Disclaimer: “These screening results are intended to support awareness and next-step guidance and do not provide a medical diagnosis.” Any Severe domain still offers professional referral. The technical AI availability detour is removed from current results. Earlier records remain earlier records, with no current-rule reinterpretation. All builds bypass the legacy facial placeholder route.
- Activity/assessment copy is clearer, but approval gates, saved history and disabled automatic progression are unchanged. Explicit development-only warning branches remain warnings when deliberately enabled outside review mode; they are not presented as approved care content.

## Optional profile photos

Registration allows no photo, gallery selection, preview, camera capture on supported Android/iOS, replacement and removal. Existing children can edit the photo by tapping their Home avatar. Active-child and child-selector avatars are compact; missing photos use the default child icon.

Photos are **local-only**. Firebase Storage is not introduced, no upload/download URL or photo bytes enter Firestore, and no remote security rules were changed. Files are private to the app under `profile_photos/<SHA256 parent ID>/<SHA256 child ID>.png`. Reads and writes check the signed-in owner before/after asynchronous work. Parent/child keys and FutureBuilder keys prevent cross-parent or cross-child image reuse. Parent changes during selection/save invalidate completion. Replacement overwrites the old owned file; removal deletes it. The original gallery item is never deleted.

Android uses application-support storage with explicit photo exclusions from cloud backup and device transfer. iOS uses application cache so photos are excluded from backup; the OS may remove these local photos and users may need to select them again. iOS runtime behavior is not verified on this Windows machine. App data clearing/uninstallation removes local photos; photos do not sync between devices. Photo-picker temporary files are OS-managed cache; lost results after process death are discarded because their parent/child binding cannot be trusted. The user selects again; no startup initialization is added for the picker.

The picker requests a maximum 512×512 image at quality 80 without full metadata. The store rejects input over 8 MB or undecodable content, resizes to at most 512×512, and re-encodes as PNG (maximum 2 MB), discarding EXIF/GPS and animation. No image bytes, paths or URLs are debug-logged. A photo never participates in screening, score calculation, assessment, PDF health data or ML/DL.

Camera/gallery open only after the parent's explicit action. Android delegates capture to the system camera and uses the platform picker without adding app CAMERA or broad gallery/storage permissions. Gallery does not require camera access. iOS usage descriptions cover profile identification only; access is requested by the picker when invoked. Cancel retains the previous preview, denied/restricted access shows optional recovery guidance, and registration can continue without a photo. No microphone permission is added.

## Models and safety

Zero real `.tflite` / `.lite` binaries are present. `DOMAIN_MODEL_HANDOFF.md` lists the four required binaries and metadata, ten-feature IDs, encodings, normalization, missing-data policy, output class order and provider validation vectors. The new domain contract is a disabled preparation interface, not a working four-model classifier. Actual artifacts, interpreter/vector verification and provider/client approval are still required. No clinical validation is claimed.

**Facial-image-based ASD inference is not enabled in the application.** The questionnaire has no facial step. A future non-image interface remains unimplemented/inactive. No facial confidence or fake combined probability is produced.

## Validation

Validation completed on the Android emulator:

- `flutter analyze`: no issues.
- `flutter test`: 340 passed.
- Client-review configuration run: 18 passed (a subset rerun with review flags, not 18 additional unique tests).
- `integration_test/client_feedback_native_test.dart`: 4 passed, covering normal, dark, large-text and Urdu RTL modes. These use isolated fake account/screening fixtures and temporary local photos; they do not write clinical fixtures to the live account. Registration, DOB year, Home avatars/child switching, Screening landing/results and Settings were rendered without reported overflow. Screenshots were reviewed for normal, dark, large-text and Urdu layouts.
- Manual system-picker smoke check: gallery selection, preview, save and Home avatar worked. Android system camera captured the emulator test scene and returned its preview as a replacement. Cancelling gallery selection retained that preview. Removing the temporary profile image and saving restored the existing child's default avatar. The signed-in account and cloud child/history were preserved.
- Permission-denied/permanently-denied paths are covered by injected picker failures in Flutter tests; physical-device and iOS permission behavior have not been tested.
- Storage security tests: not applicable (no Firebase Storage integration or rules introduced). Local ownership, replacement/removal and late-completion isolation are tested in Flutter. No rules were deployed.

The normal Android debug application built and launched with the existing client-review flags and ignored Maps key file. APK metadata is version `0.9.0`, build `5`. The verification artifact is `build/qa/AutiSense-Build5-Verification.apk`; the normal `build/app/outputs/flutter-apk/app-debug.apk` was restored after the separate native test harness run, and both have SHA-256 `5A7EBA1BB3E9A49069E096CDB5E701CFEE7E162DC84F1DA0CBC96062DBAC73C7`.

The named client-review APK and Desktop Build 4 APK were not rebuilt/replaced. Both retain SHA-256 `A3ED371750C8D1CB88E24BCC9D15DC8C02C17816DE7EEFC3745660003BC23AAF`. Build 5 verification is emulator-only; it is not a physical-device readiness claim. Urdu wording still requires linguistic approval, and real model artifacts/provider validation remain outstanding.

## Changed files

- `pubspec.yaml`, `pubspec.lock`: build number and official photo/path/hash dependencies; generated platform plugin registrants update with dependency resolution.
- `lib/services/local_child_photos.dart`, `lib/widgets/profile_photo_editor.dart`, `lib/widgets/child_avatar.dart`: local photo service/editor/avatar.
- `lib/state/app_state.dart`: lazy local-photo service ownership/disposal only; no Firebase flow changes.
- `lib/screens/child_registration/child_registration_screen.dart`, `lib/widgets/cards/child_profile_card.dart`: DOB display, optional photo and avatar actions.
- `lib/screens/settings/settings_screen.dart`, `lib/widgets/data_status.dart`, `lib/widgets/screening_summary.dart`, `lib/screens/progress/progress_screen.dart`, `lib/screens/onboarding/onboarding_screen.dart`, `lib/screens/referral/referral_screen.dart`, `lib/core/startup/startup_diagnostics.dart`, `lib/app.dart`: parent-facing copy only.
- `lib/screens/screening/{project_rubric_screen,screening_result_screen,ml_result_screen,screening_history}.dart`, `lib/screens/combined_result/combined_result_screen.dart`: result wording and removal of inactive technical/facial detours.
- `lib/support/screens/{exercise_screen,assessment_screen}.dart`, `lib/support/widgets/notification_settings.dart`: wording only; safeguards unchanged.
- `lib/ai/models/domain_model_contract.dart`: inactive model handoff and non-image interface.
- `lib/l10n/app_en.arb`, `lib/l10n/app_ur.arb`, `lib/core/l10n/catalog.g.dart`: localized new copy (Urdu linguistic approval remains pending).
- `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/res/xml/photo_{backup,extraction}_rules.xml`, `ios/Runner/Info.plist`: local-photo backup exclusions and iOS purpose strings.
- `test/client_feedback_build5_test.dart`, `test/widget_test.dart`: photo/isolation/permission/DOB/product/result coverage. Existing UI assertions updated in `test/{phase_two_widget,phase_three_widget,phase_four_widget,screening_landing,screening_integrity_audit,startup,assessment_policy_safety}_test.dart`; no scoring/ownership assertions removed.
- `integration_test/client_feedback_native_test.dart`: explicitly enabled native fixture QA harness, separate from the application entry point.
- `DOMAIN_MODEL_HANDOFF.md`, this document: current requirements and limitations.
