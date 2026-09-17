# Referral map reliability — client review

## Finding and scope

Build 5's retained Android ANR report records an input-dispatch timeout (5,008 ms waiting for a key event). The observed failure occurred with the embedded Maps WebView active. The exact blocked native stack was not established; eager WebView startup, an automatic reconstruction after timeout, and incomplete explicit page shutdown were identified as avoidable contributors. This is a suspected cause, not proof of a particular Chromium defect.

Only Referral map lifecycle/presentation, relevant tests and build metadata are changed. Screening, Firebase ownership, history, profile photos, assessment, notification/PDF, localization catalogs, model state and branding remain unchanged.

## Behavior

- Opening Referral renders its existing categories, city/location search, real Places results and external links without constructing a WebView. The search CTA is `Find nearby options`.
- `View Interactive Map` is an explicit opt-in. No startup prewarm or tab-open map initialization remains.
- Each map attempt has an 18-second overall readiness deadline. Awaited setup and scene platform calls have four-second limits. Failure invalidates late callbacks, removes the platform view and shows a compact `Interactive map is temporarily unavailable.` notice with `Try Again` and `Open in Google Maps`.
- There are zero automatic retries. Only another explicit user action starts a new attempt. Appearance rebuilds and result changes do not reconstruct a map; scene updates only run when scene data changes.
- Closing the map, leaving the Referral tab, backgrounding/inactivating the app or disposing the screen removes the WebView. Timers are cancelled and callbacks invalidated first. Bounded best-effort page stop, bridge removal and navigation to `about:blank` each have a two-second limit; navigation never awaits cleanup. Platform-view removal is the framework's native-view disposal mechanism.
- No periodic Dart or JavaScript bridge polling exists. Searches and Directions use independent external Google Maps URLs and do not require an embedded map/key. No providers are fabricated.
- The existing history test verifies loading stops at its deadline and late records recover the same app state. No history change was necessary.

## Validation

- Analyzer: no issues.
- Flutter: 346 passed, including six new WebView lifecycle/timeout/platform-stall tests, existing missing-key external fallback, responsive Referral checks and history recovery.
- Review configuration: 1 passed.
- Firestore security: 48 passed on local emulator; no deployment.
- Maps JavaScript: 4 passed.
- Native Maps: 2 passed, including real WebView invalid-key/setup failure returning to stable fallback.
- Normal candidate APK: Referral remained open for 92 seconds without a map controller or ANR. Explicit interactive map load succeeded in 12,793 ms, with live Lahore Places results/markers. The external action opened `com.google.android.apps.maps`.
- Three Home/Referral round trips, switching tabs during map loading, and background/foreground during map loading passed. The map stayed closed on return until explicit user action. No new AutiSense ANR event/dialog was observed in completed post-change checks.
- QA environment limitation: after the first external Google Maps handoff, the entire emulator/ADB became unresponsive while Windows had approximately 565 MB free RAM. Stopping the idle Gradle daemon did not recover it; Pixel_7 was restarted without wiping data. The lifecycle checks were repeated successfully afterward. This interruption is not evidence of a confirmed AutiSense ANR, and is not omitted from the readiness record. Physical-device verification remains outstanding.
- Build increment to 0.9.0+6 followed the completed reliability checks. Final artifact details are recorded in the client handoff.

This is a client-review reliability change, not a production or clinical validation claim. Native WebView/runtime failures cannot be categorically ruled out on every device by Dart deadlines.
