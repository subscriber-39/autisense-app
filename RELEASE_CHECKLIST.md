# Release and FYP handoff checklist

## Current client reconciliation

AutiSense display name, supplied logo, Android/iOS icons and native splash assets are now generated. Earlier placeholder-branding statements below are historical. Questionnaire baseline is `autisense_screening_10x4_v1`, 10/domain and 40 total; current project rubric and 50/50 future configuration are distinct from unavailable ML/DL inference. See `CLIENT_RECONCILIATION_UPDATE.md` for current tests/deployment and exact macOS steps. Never distribute the in-memory `tool/client_preview.dart` QA target; production entry point remains `lib/main.dart`. A reviewed model now requires matching validation vectors as well as metadata/binary. Native artwork generation does not establish iOS runtime or store approval.

This is a development screening/support application, not a clinically validated or store-ready medical product. A successful APK build does not resolve content, consent, clinical, operational or distribution approvals.

## Android identity and signing

- Current application ID remains `com.example.autism_care_app` to preserve the registered Firebase app and installed data. Select the final organization-owned ID before public distribution; register that ID with Firebase/Maps and regenerate matching configuration deliberately.
- App display name is `Autism Care`; current version is `1.0.0+1`. Increase version/build numbers for each distribution. `minSdk`, `targetSdk`, compile SDK and NDK follow the installed Flutter toolchain; review the resolved merged manifest and current store requirements before release.
- Release builds **no longer fall back to the debug signing key**. Supply `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` through a secure local/CI environment. Without them, release artifacts are unsigned. No private key was generated or added.
- Build `flutter build appbundle --release` with signing configured. Keep upload credentials outside the repository, verify the certificate, and enroll/configure Play App Signing. Review the [Flutter Android release guide](https://docs.flutter.dev/deployment/android) before distribution.
- Retain default Flutter/Android shrinker behavior; do not add blanket `-keep class **` rules. Exercise Firebase, notifications, Maps and the actual supplied model on a signed release artifact before relying on R8 compatibility.
- Debug content requires `kDebugMode` and an explicit define. The ML fallback and development screening-score configuration are also debug-gated. Never enable a development model in a release build.

## Firebase and rules

- Confirm generated Dart/native client configuration targets the intended project (`autism-care-app-a7c34` in this workspace). Firebase client configuration is not a server credential. Review its API restrictions separately in the Console.
- Preserve parent UID ownership and child/session hierarchy. Run the emulator security suite before publishing any rules.
- Phase 5 adds a narrowly scoped authorization hook for an administrator-published assessment version at `parents/{uid}/children/{childId}/exercise_content/assessment`. Clients cannot write this catalog. Publish matching rules before enabling such a reviewed version; the currently disabled bundle continues using the existing development contract.
- The Phase 5 rules file is prepared/tested locally; it is not automatically deployed as part of a visual/readiness phase. After operator review: `firebase deploy --only firestore:rules --project autism-care-app-a7c34 --non-interactive`. Read back the live release and compare it to `firestore.rules`.
- Before public use: App Check enforcement plan, quotas, monitoring, recovery, least-privilege administrator roles, consent/retention, and a complete authenticated account-deletion backend. Do not implement deletion as a partial document delete.

## Maps and Places

The existing client uses native Maps configuration and a Firebase-authenticated HTTPS Places proxy contract; no unrestricted server key belongs in Dart. [Maps Flutter setup](https://developers.google.com/maps/flutter-package/config) and [key security guidance](https://developers.google.com/maps/api-security-best-practices) are the operator references.

1. Select the intended Google Cloud project, configure billing/quotas, and enable Maps SDK for Android, Maps SDK for iOS, and Places API (New).
2. Use separate keys. Restrict Android by application ID + actual signing SHA-1, and restrict its API to Maps SDK for Android. Restrict iOS by final bundle ID and its Maps SDK.
3. Set `GOOGLE_MAPS_API_KEY` in the Android build environment / iOS Xcode build setting. Native code reports only availability to Dart. Keys embedded in mobile applications are extractable; restrictions are essential.
4. Deploy the trusted HTTPS proxy with its Places key in server secret storage. Verify Firebase ID tokens, validate/rate-limit search inputs, use narrow field masks, honor attribution/retention requirements, and avoid logging child data or coordinates.
5. Set the public endpoint `--dart-define=PLACES_PROXY_URL=https://<approved-host>/search`. Follow the request/response schema in `PHASE_4.md`. This repository contains the client architecture; no hosted proxy/credentials or live specialists are supplied.
6. Test invalid/missing keys, denied/off location, manual area search, results/details/directions/call, attribution and quota exhaustion. Missing configuration must retain the fallback.

## iOS procedure — requires macOS

1. Install compatible Flutter/Xcode/CocoaPods, run `flutter doctor`, and open `ios/Runner.xcworkspace` after `flutter pub get` and `pod install` in `ios`.
2. Confirm the final Runner bundle ID, deployment target and team. Register the exact app with Firebase; use FlutterFire configuration for Android **and** iOS to preserve both platform options. Verify `DefaultFirebaseOptions.currentPlatform` initialization before Auth/Firestore. Follow [Firebase Flutter setup](https://firebase.google.com/docs/flutter/setup).
3. If native Firebase configuration is used, add the correct `GoogleService-Info.plist` to the Runner target without duplicating configuration from another project.
4. Set the restricted iOS Maps key as `GOOGLE_MAPS_API_KEY`; Info.plist and AppDelegate already support conditional Maps initialization.
5. Verify the when-in-use location usage string. Local notification permission is requested through the package, not an invented Info.plist notification string. AppDelegate retains the notification-center delegate. This app does not use APNs push notifications; do not add push/background modes without implementing the corresponding service.
6. Test opt-in/denial, scheduled local delivery, time-zone changes, background/resume, PDF sharing, English/Urdu, large text, VoiceOver and actual reviewed model inference on physical devices.
7. Replace placeholder AppIcon assets with approved institution-owned assets; verify all required sizes. Configure distribution signing/profiles, archive in Xcode, validate and distribute through TestFlight before App Store submission.

No iOS runtime verification is claimed from Windows.

## Content, model, branding and privacy gates

- Install licensed/reviewed exercise videos, instructions and phase mapping using `CONTENT_REQUIREMENTS.md`.
- Supply a reviewed assessment instrument, matched version registration, translations and threshold reconciliation. The SRS overlap remains unresolved; automatic phase progression is disabled.
- Supply the validated `.tflite` model **and** complete metadata/test vectors from `AI_MODEL_REQUIREMENTS.md`. A binary alone does not authorize enabling the model. No facial-health inference is provided.
- Replace privacy draft with approved versioned copy and implement consent, retention and full deletion. Review child-data handling, local caches and explicit PDF sharing.
- Obtain final launcher/adaptive/icon foreground/background assets, iOS AppIcon set, splash mark, usage permissions and institutional name. Current Flutter/native placeholder branding remains intentional, not a final logo.
- Review every Urdu translation and English fallback, clinical terminology and mixed-script report. Font licensing files are bundled; no runtime font fetch is needed.

## Distribution gate

Run pub get, analyzer, all Flutter tests, security tests, debug and release builds, plus `UI_QA_CHECKLIST.md`. Use a disposable test emulator for integration workflows. Verify signed release startup, lifecycle/offline behavior, notification delivery/reboot, performance, accessibility and crash monitoring on real Android/iOS devices. Complete Play Data safety / App Store privacy details, age/content ratings, reviewer instructions, privacy/support URLs, institutional permissions and clinical/legal review before submission. No store upload is performed by this phase.
