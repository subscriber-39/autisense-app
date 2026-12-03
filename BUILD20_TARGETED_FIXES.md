# AutiSense Build 20 targeted fixes

Version: `0.9.0+20`

Build 20 is limited to two client-requested corrections:

- Child eligibility uses the actual date of birth and accepts 24 through 72 completed months inclusive. Registration, Add Another Child, editing, the DOB picker, and new screening creation use the same boundary. Existing out-of-range profiles and their history are preserved, but they cannot start a new screening.
- The progress-comparison screen replaces committed mojibake separators with ASCII-safe `->`, `|`, and `-` text. Question content, reverse scoring, domain comparisons, routine history logic, and Urdu support are unchanged.

Validation completed on December 3, 2026:

- `flutter analyze`: no issues.
- Focused Flutter tests: 51 passed.
- Focused Android integration test: 1 passed.
- Exact `0.9.0+20` APK installed and launched on the Android emulator.

Physical-device testing remains waived. Firebase rules and services were not changed or deployed.
