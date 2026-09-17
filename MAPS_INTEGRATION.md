# AutiSense Maps: client-review prototype

## Current implementation

This is a Google Maps Demo Key prototype, not a production Maps implementation. Google documents no-billing demo access with limited, changeable quotas and no user-generated photos/reviews. See [Demo Key capabilities](https://developers.google.com/maps/demo-key).

`ReferralScreen` retains the existing location and link services. `DemoPlacesService` implements the existing `PlacesService` interface using HTTPS Places API (New) Text Search. `ReferralMap` is an isolated `webview_flutter` adapter rendering Maps JavaScript API, Advanced Markers and selection events. `ReferralMapScene` and its selection callback are the replacement boundary for a future native adapter. Search does not depend on the WebView being ready.

The tab container passes an active flag to Referral; the WebView is created only while Referral is visible. No Maps, Places or permission request is added to startup. No screening, Auth, Firestore, exercise or assessment logic was changed.

## Local configuration

Save `.env.maps-demo.json` in the project root locally:

```json
{"AUTISENSE_MAPS_DEMO_KEY":"YOUR_DEMO_KEY"}
```

Replace the placeholder locally only. `.env*` and `*.local.json` are ignored by Git. Do not paste the key into source, documentation, tests, screenshots, chat, terminal commands or logs. The checked-in HTML contains a configuration placeholder populated in memory; it never contains the real key. The helper validates presence without printing values.

PowerShell, from the project root:

```powershell
.\tool\maps_demo.ps1 run
.\tool\maps_demo.ps1 build
```

Equivalent commands that keep the key off the command line:

```powershell
flutter run --dart-define-from-file=.env.maps-demo.json
flutter build apk --debug --dart-define-from-file=.env.maps-demo.json
```

The direct `--dart-define=AUTISENSE_MAPS_DEMO_KEY=<LOCAL_VALUE>` form is also supported, but the file-based invocation avoids shell-history/process-command-line exposure. Do not use verbose build/network logging with a real key. Generated build output and local configuration are not for source control.

`dart-define` prevents accidental source commits; it does **not** make a client key cryptographically secret. The value is recoverable from a compiled APK and runtime requests. Share this debug APK only as a review prototype. Never substitute a privileged server credential.

`AUTISENSE_MAPS_MODE` defaults to `demo`. Effective modes:

- `demo`: nonempty Demo Key, WebView map and Demo Places search.
- `unavailable`: missing key or explicitly unavailable mode; manual/external search remains.
- `production`: reserved adapter boundary, no demo-key requests or review label. A production native/search adapter must be implemented before enabling in-app production maps; the current build falls back externally in this mode.

With no define, the app builds normally and Referral opens with the external-search fallback. No real credentials are required for automated tests.

## Search, location and data

Central search intents: Autism support; Developmental pediatrician; Child psychologist; Child psychiatrist; Speech therapist; Occupational therapist. These are text queries, not verified place types or clinical qualifications. Manual input accepts a city, area or relevant query.

Places Text Search requests only ID, display name, formatted address, coordinates, phone and required provider attributions. Returned names/addresses are displayed verbatim. Missing coordinates/names are not invented; empty results remain empty. Ratings, photos, reviews, credentials, open-status assumptions and specialization claims are not displayed. Search uses English/Urdu language codes; UI catalog translations remain subject to normal linguistic review. See [Text Search fields and requests](https://developers.google.com/maps/documentation/places/web-service/text-search).

Location is requested only after tapping Use current location, using the existing Geolocator architecture. A successful fix centers the map and triggers search with a 10 km **bias**, not a guaranteed radius filter. Distances, when available, are approximate straight-line distances computed from returned coordinates, not travel distance. Denial preserves manual entry, permanent denial offers Settings, disabled services and timeouts give specific guidance. An ordinary denial does not trigger repeated prompts on the retained Referral screen.

Only the query/area and permission-granted coordinates are sent for search. No child identity, date of birth, answers, score, parent email, Firebase UID or Auth token is attached to Demo requests. Coordinates and Google results stay in Referral memory; there are no Firestore writes or saved Google search history. SDK console messages and server error bodies are not forwarded to application logs/UI.

Selecting a marker highlights and scrolls to its result. Selecting a card focuses/highlights the marker. Pan/zoom and Google attribution remain accessible. Reduced motion disables Flutter selection/scroll animations and uses immediate map camera changes. Map appearance follows light/dark and English/Urdu settings.

Search controls, categories and result cards follow system text scaling. Android WebView text zoom stays at 100% so Google's fixed-height map controls and attribution fit; map pan/zoom remains available. Long category labels wrap, including Urdu at 2× text.

Directions opens an official HTTPS Google Maps URL with destination coordinates/Place ID; the system chooses Maps or the browser. A launcher failure attempts the platform default and then displays a safe error. No Routes API call is needed. Call appears only for an actual returned, sanitized phone number and opens `tel:`; no phone-call permission is requested.

## Failure handling

- Map readiness: 18-second bound, visible failure and Retry map. A failed/retired map cannot accept late ready events.
- Places: 15-second HTTP timeout plus 18-second UI bound. Missing/invalid key, quota, network and service failures retain retry/manual/external search.
- Location: 12-second device fix limit plus 15-second UI bound.
- Editing the query/category invalidates pending results; late completion cannot overwrite the new query.
- External search is enabled even while an in-app request is loading/failing.
- Retrying uses the current input. No fake providers fill failures or empty states.

## Production migration

Before production, configure a billing-enabled Google Cloud project, enable Maps SDK for Android/iOS and the intended production Places APIs, and replace the map/search adapters. The existing native dependency/configuration is retained for that migration; the Demo Key is never passed to the native Maps SDK.

Use separate platform/API-restricted keys. Android Maps key restrictions use the existing package ID plus the actual release signing certificate **SHA-1** (including Play App Signing when applicable). Record release SHA-256 as well for the platform/App Check integrations that require it; SHA-256 does not replace Maps' SHA-1 restriction. Restrict iOS keys to the actual bundle ID. A future browser key requires appropriate website restrictions; never reuse a native or server key indiscriminately. Keep server Places credentials server-side when adopting the existing proxy boundary, with authentication, quotas and minimal fields. Review privacy/attribution, quotas, monitoring and store-release signing before distribution.

See [Google API security guidance](https://developers.google.com/maps/api-security-best-practices) and [Flutter WebView package](https://pub.dev/packages/webview_flutter).

## Validation record

September 10, 2026:

- `flutter pub get`: passed. `flutter analyze`: no issues.
- `flutter test`: **242 passed**, including 35 focused Referral tests. Tests use injected services/maps and require no Google network or real key.
- `node --test test/referral_map_bridge_test.cjs`: **4 passed**, exercising the actual HTML JavaScript bridge.
- Firestore security suite: **48 passed** against the local emulator. No Firestore rules, schema or ownership changes; no rules deployment in this task.
- Widget layout checks: 360, 390 and 430 dp; English/light and Urdu/dark at 2× text, including category glyph bounds and populated results.
- Real locally configured Demo Key: Android WebView map, current-location search, manual Lahore search and actual markers worked. Autism support, Developmental pediatrician and Child psychologist each returned 10 real results in the live QA queries. Results are Google search matches, not verified clinical recommendations.
- Native marker selection highlighted/scrolled its card. Directions opened Google Maps; Call opened the dialer with a returned number, without placing a call. Dark map, Urdu RTL and large-text layouts were exercised.
- Emulator map-ready samples: approximately 18.3 seconds on a heavily loaded cold WebView, then 14.4, 6.9 and 3.6 seconds. An earlier map timeout recovered with Retry. The bounded failure UI remains intentionally available; demo/network performance is not guaranteed.
- Literal-key scan: zero matches across 139 source/asset/test/helper files. Local configuration and generated artifacts are ignored. This workspace has no Git metadata, so Git history could not be inspected.
- A credential representation in an earlier local build log was redacted. The helper clears the inherited `DEBUG` environment variable to prevent Gradle argument echoing. The final build log contains no key; do not enable verbose build logging.
- Final universal Android debug APK built successfully and was installed/launched on `emulator-5554`. It contains arm64-v8a, armeabi-v7a and x86_64 libraries (221,531,190 bytes). SHA-256: `1C7A6624C0005D3D42AA623E991BDDBF1C381314D4124D6897065172C22652AF`.

Files: `referral_screen.dart`, new `referral_map.dart`, new `demo_places_service.dart`, `referral_service.dart`, `assets/referral/map.html`, the Referral active flag in `app_shell.dart`, English/Urdu catalogs and generated catalog, dependency manifests, `.gitignore`, `tool/maps_demo.ps1`, this document, new Referral/bridge/native QA tests, and two existing UI test label expectations. No questionnaire, scoring, startup, Auth, exercise or assessment implementation changed.

Dependencies: `webview_flutter` and its Android implementation `webview_flutter_android` (both 4.14.1); the latter configures map text zoom. Their platform interface and WKWebView implementation are resolved transitively.

Opt-in native invalid/missing-key QA (no real key and no Firebase initialization):

```powershell
flutter test integration_test/referral_native_failure_test.dart -d emulator-5554 --no-uninstall --dart-define=AUTISENSE_RUN_MAPS_NETWORK_QA=true
```

Rebuild/install the normal `lib/main.dart` app afterward with `adb install -r`. Always pass `--no-uninstall`: Flutter's integration runner otherwise removes the test application and local data after testing. Never clear application data to run these checks.

Both native missing/invalid-key tests passed. During this run, the emulator showed an Android unresponsive-app dialog; normal-app responsiveness requires separate smoke verification. The initial test command omitted `--no-uninstall`, so the runner removed the local emulator installation/sign-in state afterward. The harness never initialized Firebase or deleted cloud data. The normal review APK is reinstalled; the existing account must sign in again.

Follow-up after the user signed in: native permission denial displayed manual-city guidance without another prompt; Lahore remained editable. With Wi-Fi/mobile data disabled, search displayed a bounded error with Retry and external search. Restoring connectivity and pressing Retry returned real places and markers. The signed-in account and child also restored after a normal force-stop/relaunch; no installation/data cleanup was performed in this follow-up.

Final visual follow-up exercised English at 2× text and Urdu RTL/dark with wrapped category labels, search controls and real map results. Android System UI itself showed an unresponsive dialog during the font/locale transition; it recovered and the visual check continued. This emulator instability and the earlier map timeout remain QA caveats, not a claim of guaranteed responsiveness. Network connectivity, English/system-theme preferences and 1× font scale were restored. Location permission remains denied after the denial check; the parent can grant it through Android Settings if desired.

No application code changed in this follow-up, so the tested APK and automated test counts above remain applicable.
