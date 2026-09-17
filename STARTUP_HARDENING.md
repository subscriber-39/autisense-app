# Cold-start hardening

The pre-fix Android logs reproduce the failure inside Firebase.initializeApp, before Auth/session restoration or Firestore reads. One prior launch took 17.474 seconds (07:51:46.123 to 07:52:03.597); a fresh reproduction took 15.219 seconds (08:42:00.310 to 08:42:15.529). Both crossed the existing 15-second UI bootstrap deadline. The pending native call succeeded, but the old timeout wrapper did not adopt that late success until Retry. This identifies the app-level recovery defect; it does not establish a network/server defect or identify an individual native plugin's internal latency. Debug emulator starts under build load also spend time starting the Flutter engine before Dart logs begin.

Changes:
- Dispatch the same DefaultFirebaseOptions.currentPlatform initialization before the initial Flutter widget build. Auth and Firestore instances are still accessed only after Firebase initialization completes.
- Use a 20-second visible Firebase/bootstrap deadline and retain Retry, based on measured 16.616-17.474 second native calls (rather than an unbounded or minutes-long wait). Auth/child/history retain their 12-second bounds; parent retains its 12-second write deadline. A successful pending operation now automatically adopts its state even after that deadline. Retry shares the same pending operation; a real failed operation can start again. Unmounted late states are disposed.
- Remove device preference reads from the bootstrap await. They have a separate three-second bound, default fallback, disposal guard and revision guard against overwriting a user's newer choice.
- Remove eager timezone database initialization from Firebase bootstrap and SupportHost. Resolve timezone data lazily when a non-UTC support schedule needs it. Optional notification initialization remains lazy.
- Add stage-only elapsed-time diagnostics for Firebase, Auth, parent, child, history, preferences, support records/config/content, and notifications. Logs do not include UID/email or raw records.
- Keep parent, child and history deadlines/retry behavior. Parent remains an essential bounded gate; child/history show existing Home data states. Support loading occurs after Home, not within the bootstrap future. Maps/PDF/model/content services are not prerequisites for Firebase/Auth routing.

Regression coverage includes late success without Retry, shared pending Retry, failed-operation Retry, late unmount disposal, silent Auth/data deadlines, signed-out onboarding and signed-in restoration. No screening or unrelated UI logic changed.

Validation: final analyzer passed with no issues; 152 Flutter tests passed. Final normal-target debug APK built successfully in 90.2 seconds and installed with adb install -r. Cold-launch verification uses Android force-stop/start (new process), without clearing the real account. An isolated temporary Android user provides a real signed-out Firebase state without signing out the primary user.

An intermediate architecture build retained the original 15-second deadline: ten signed-in cold starts passed, but the first launch in a newly created Android user took 16,616 ms inside Firebase init. It crossed that deadline and then recovered automatically without Retry. This evidence motivated the final bounded 20-second essential-bootstrap budget; the architecture and recovery changes remain essential, and the budget does not include preference, notification or support work.

A post-emulator-reboot diagnostic then exposed a separate 12,331 ms parent timeout in the default Firestore get (before its SDK server-to-cache fallback). Returning parent profiles now use a two-second bounded Source.cache read first; cache miss/unavailability retains the original server read and transactional creation. Other errors are not swallowed. Parent identity is still selected from the authenticated UID; child/history ownership and fresh subscriptions are unchanged. Parent metadata can initially reflect the SDK cached copy. The overall parent deadline remains 12 seconds.

Additional cache regression tests cover an authenticated owner-scoped cache hit, unavailable-cache server fallback and surfaced cache permission errors. The final cold-loop includes the first launch after installation (Firebase measured 18,394 ms); a 20-second bound retains a small finite margin over the observed cold native work. These are debug-emulator measurements, not physical-device or release-mode performance guarantees.

## Final recorded native verification

20 distinct process cold starts on the final debug APK: 10 signed-in (0 watchdog timeouts) and 10 signed-out in the temporary Android user (2 watchdog timeouts). All 20 produced the expected restored Auth state; signed-in attempts loaded the child snapshot. No Retry was tapped. The two signed-out Firebase calls took 27,242 ms and 23,059 ms and recovered automatically. This is not a claim of timeout-free operation.

The secondary-user test environment repeatedly dropped ADB and later displayed Android **Process system isn’t responding** over the rendered AutiSense onboarding. An earlier UI dump showed its lock screen. Thus the signed-out series is startup/recovery stress evidence, not ten clean foreground UI passes. Onboarding was visually observed underneath the Android system dialog. The native internal cause of the slow Firebase handshake is not established by Dart timings alone.

| Stage | Min ms | Max ms | Mean ms |
|---|---:|---:|---:|
| Firebase init | 4130 | 27242 | 12654 |
| Auth restore | 73 | 889 | 282 |
| Parent load | 1010 | 8904 | 2652 |
| Child load | 1332 | 5612 | 2359 |
| Preferences restore | 134 | 1154 | 425 |

After-Home sample: history 805 ms; support records 2,510 ms; assessment configuration 15 ms; reviewed content 3 ms. Notifications did not initialize in this opted-out startup. The Firebase timing starts before the UI bootstrap watchdog because main dispatches the handshake before runApp; native-stage elapsed time can include that head start. Cold-process wall time also includes Android/Flutter-engine startup and is not the same metric.

Changed implementation files: lib/main.dart, lib/app.dart, lib/services/firebase_bootstrap.dart, lib/services/firestore_service.dart, lib/state/app_state.dart, lib/core/startup/startup_diagnostics.dart, lib/support/models/support_models.dart, lib/support/widgets/support_scope.dart, lib/support/state/support_controller.dart, lib/support/services/notification_service.dart. Tests: test/startup_test.dart and test/startup_parent_cache_test.dart. No Home/screening logic, Firebase identifiers or security rules changed.

Cleanup note: the temporary Android user was successfully removed. A subsequent primary-user restoration attempt during continuing Android system instability hit the parent 12-second deadline (12,043 ms); this is additional to the two watchdog events in the 20-launch table. A device reboot without data clearing was used to restore the normal foreground environment. The changes fix sticky Firebase late-completion and remove avoidable gating, but these emulator results do not establish fully timeout-free startup.

Final follow-up: parent loading now adopts late successful results through the original future, before applying the 12-second UI deadline, with disposal/session/attempt guards. This addresses the cleanup/reboot parent recovery gap without lengthening its deadline. A new regression test verifies timeout-to-Home recovery without Retry; full Flutter suite now passes 153 tests. The 20-process table above predates this final parent-only recovery addition; its signed-out code path is unchanged. Final primary-user native verification is recorded separately below.

## Final APK verification after parent late-success fix

The final APK built in 83.7 seconds, installed successfully without clearing data, and passed 10 additional signed-in process cold starts: all restored parent/child data; zero watchdog events; zero app Retry taps. This brings the two main verification rounds to 30 launches across revisions (the preceding 20 plus these 10). The signed-out path was not changed by the final parent-only patch, but its earlier OS-unstable measurements are not claimed as clean foreground passes on this exact APK.

| Final signed-in stage | Min ms | Max ms |
|---|---:|---:|
| Firebase init | 4046 | 8631 |
| Auth restore | 62 | 208 |
| Parent load | 1351 | 7218 |
| Child load | 1436 | 2345 |
| Preferences restore | 116 | 313 |

The final foreground Home was visually inspected with the existing signed-in parent and Test Child 1 restored. The temporary Android user was removed; only Owner remains. No credentials were requested or account data cleared. Final analyzer: no issues. Full Flutter suite: 153 passed; final focused startup/cache rerun: 18 passed. Remaining validation limitation: clean signed-out foreground testing on a stable emulator/device, since the isolated-user stress run encountered Android system ANRs and two automatically recovered SDK watchdog events.
