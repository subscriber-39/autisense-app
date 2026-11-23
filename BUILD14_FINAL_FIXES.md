# AutiSense Build 14 final fixes

Version: `0.9.0+14`

Build 14 preserves the existing questionnaire, ensemble inference, Firebase data model, personalized 15-day routine, 40 activities, 18 offline videos, referral flow, progress reporting, and PDF behavior. It addresses the final client-reported stability and navigation defects without deploying Firebase services or changing production data.

## Resolved defects

- Participation saves now await persistence, read the saved record back, reject mismatched readback, preserve form input after failure, prevent duplicate requests, and refresh the routine only after confirmed success.
- The routine reloads current participation records after returning from an activity, allowing `Finish Day and Continue` to reflect final persisted responses.
- Completed days remain green; days finished with declined, stopped, or skipped activities remain amber. Selected-day headings and activity content stay synchronized.
- The Home screening card and quick action use one child-aware screening navigation path.
- Routine referral navigation reuses the existing Referral screen inside a valid Material route and supports returning to the same routine.
- The activity player provides embedded play/pause, seek progress, elapsed/total time, replay, buffering/error states, fullscreen entry/exit, responsive portrait/landscape layout, and lifecycle-safe pause/disposal for the existing offline videos.
- `Archive Child` is no longer shown on the Home card. Existing child data and archive support are not deleted.
- `Earlier parent-selected routines` is no longer shown. Existing legacy records are retained.

## Root causes

- The participation screen previously treated callback completion as success without verifying persisted readback, while the routine loader could close over stale pre-navigation data.
- The Finish Day state therefore could remain stale even after a participation record had been written.
- The two Home screening buttons used different navigation paths and error-state gating.
- Referral was pushed as a tab body without the Material/Scaffold context required when used as a standalone route.
- The previous fullscreen video layout did not fully constrain portrait video content on a landscape display.

## Verification

- Flutter analyzer: no issues.
- Flutter tests: 559 passed.
- Build 14 focused widget/store regressions: 5 passed.
- Firestore security tests: 67 passed against the demo emulator project.
- Guarded Firebase backend emulator tests: 9 passed; nothing was deployed.
- Maps JavaScript tests: 4 passed.
- Android integration tests: 28 passed, including the complete 15-day journey, responsive layouts, native model checks, PDF/result checks, and video playback controls. Two guarded native Maps negative-path cases remained skipped by their existing harness.
- The final named client-review APK installed and cold-launched on the Android emulator. Physical-device QA was not performed because no physical phone was connected.

The generated APK, build outputs, local Maps key, emulator state, and QA captures are intentionally excluded from source control.
