# Exercise formatting patch — Build 10

Scope: presentation only, continuing from the verified 0.9.0+9 exercise fix.
New source version: 0.9.0+10.

## Rendering changes

- ActivityGuidance parses the original DOCX-derived strings into named sections.
  It preserves the original question title and complete Question, Recommended
  Activity, Objective, Materials, Parent Instructions, Suggested Duration and
  Precautions text. Question wording is not edited. Video-only entries use the
  existing authoritative ScreeningQuestions content for their full question.
- Only the parent-facing Concern response line is omitted. Raw catalog guidance,
  original DOCX files, scoring/reverse-scoring, recommendations and saved data
  remain unchanged. This is not a scoring or inference change.
- ActivityGuidanceView uses bold headings, normal paragraphs, numbered parent
  instructions, bulleted precautions and consistent section spacing. Speech Q9
  subheadings retain their wording and receive inline bold emphasis.
- All library titles are bold. Smaller secondary labels use consistent domain
  capitalization: Social / Speech / Cognitive / Motor • Qn.
- The supplied English instructions remain LTR inside the Urdu RTL application;
  formatting does not imply certified Urdu medical translation.
- The reviewed 15-day schedule is still unavailable. The 0.9.0+9 safeguard remains.

## Source documents

No editable DOCX copies are included in the app or tracked delivery. The original
Motor and Speech DOCX source files remain untouched in ignored client source
storage. No document or catalog content is rewritten to achieve UI formatting.

## Verification

Automated tests verify all 40 complete questions and absence of Concern response /
risk-point terminology from presentation; all 16 supplied document instruction and
precaution blocks remain complete, ordered and unmodified. Motor Q2 and Speech Q9
heading styles are explicitly checked. Android tests open every detail screen,
capture Motor Q2 / Speech Q9, exercise small/standard/large-text/dark/RTL/landscape
layouts, and retain playback/participation regression coverage.

Final test counts, screenshot evidence and exact artifact hash are recorded in
`docs/verification/formatting-*.json` after the Android run and APK verification.
Android emulator verification is distinct from physical-device verification.

## Changed files for this formatting request

- lib/support/models/activity_guidance.dart
- lib/support/widgets/activity_guidance_view.dart
- lib/support/screens/client_activity_library.dart
- pubspec.yaml
- test/activity_guidance_formatting_test.dart
- integration_test/activity_formatting_native_test.dart
- FORMATTING_FIX.md
- CLIENT_REVIEW_HANDOFF.md (latest artifact handoff)
- docs/verification/formatting-artifact.json
- docs/verification/formatting-qa.json

The already implemented Daily Exercises patch files are retained; they are not
reset or replaced. No Firebase rules, PDF logic, model, video or scoring change is
part of the formatting request.

## Final results

Analyzer: no issues. Flutter: 458 passed. Android integration: 11 passed. All 40
actual Android detail screens checked. Motor Q2 and Speech Q9 visually checked in
the final installed APK. Six responsive cases passed. All 16 document instruction
and precaution blocks preserved. Content evidence: docs/verification/formatting-content-preservation.json.

- Project APK: C:\Users\muhammadhammad\develop\projects\autism_care_app\build\client-review\AutiSense-v0.9.0-Build10-Formatting-Fix.apk
- Desktop APK: C:\Users\muhammadhammad\Desktop\AutiSense-v0.9.0-Build10-Formatting-Fix.apk
- Size: 475303772 bytes.
- SHA-256: 64265c3fa22a2a895a160bdcaa784a5efeaa9e4c319ab9c80d623624c07cc42a

Signature valid; generated/project/Desktop/installed hashes match. Previous approved
APKs preserved. Emulator verification only.
