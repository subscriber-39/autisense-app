# Urdu localization and content safety status

Audited September 10, 2026. No APK rebuilt. No claim of approved clinical translation or clinical validation.

## Coverage

The ARBs contain 351 paired entries (350 unique lookup messages): 300 Urdu translations and 51 English fallbacks. All keys are present in both catalogs. Fallbacks are the 40 authoritative questions, four domain introductions, six health/legacy explanatory passages and the AutiSense brand. Catalog coverage is not certification of every runtime sentence or linguistic approval.

Ordinary navigation, authentication/reset, Home, child profile, screening controls, progress controls, Referral chrome, settings, generic errors/retry, notification bodies and export controls use Urdu copy. This audit translated previously English-only ordinary UI entries. Hardcoded gaps fixed: child dropdown labels, date-picker help/tooltip, password visibility tooltip, questionnaire accessibility progress label and notification payloads. Notifications use the saved UI language on refresh; existing scheduled notices may retain their earlier language until refreshed. The existing Android notification channel name/description remains English in OS Settings; channels were not recreated.

Names, emails, URLs, business names/addresses, instrument/model versions and recorded numeric values remain data, not translated prose. Google localized results are displayed as returned. Maps integration is unchanged.

Intentional health/legacy fallback keys: `copy210`, `copy220`, `copy227`, `copy236`, `copy239`, `copy249` (combined-result explanation, legacy directory disclaimer, two historical development-classifier disclaimers, screening introduction and development professional-support explanation). These are not approved Urdu wording. A separate general non-diagnosis disclaimer is available in Urdu. Unknown messages retain English instead of guessed translations.

## Questionnaire: all 40 Urdu translations require approval

Version remains `autisense_screening_10x4_v1`. Approval is required for `social_01`–`social_10`, `speech_01`–`speech_10`, `cognitive_01`–`cognitive_10`, and `motor_01`–`motor_10`, plus the four domain introductions and response instructions.

Current questions and domain introductions render directly as authoritative English, with explicit LTR direction, independently of UI locale. Their ARB values remain English. IDs, ordering, reverse items, scoring direction and version are untouched. The existing Urdu review-required notice remains. Legacy translated health-related catalog copy is review-required, not an approved instrument. Result terminology refers to project screening bands, not confirmed diagnosis. Newly translated safety explanations are draft UI copy requiring linguistic/clinical review before production, not evidence of validation.

## Assessment

No approved assessment instrument/Urdu translation is installed: the assessment section in `reviewed_content.json` remains null. Question presentation now bypasses automatic UI translation and explicitly uses English LTR. Placeholder saving remains disabled by default, including Urdu. History remains readable. Translated response buttons/domain headings do not approve the instrument. Thresholds and progression behavior are unchanged; see ASSESSMENT_POLICY_STATUS.md.

## RTL, placeholders and fonts

- Flutter's Urdu delegates supply RTL. English fallback paragraphs explicitly use LTR. Email/URL/password fields use LTR; names retain their original value.
- A real questionnaire Save & exit app-bar overflow was reproduced at 360dp, normal and 2× Urdu text. The action now has a bounded width and the toolbar grows for large text, preserving its navigation behavior.
- Atomic template substitution prevents braces inside a captured value from being substituted again. Generation/tests enforce identical placeholder names and multiplicity. Saved Yes/No answer messages are fully translated.
- Existing Inter and NotoSansArabic fonts and bundled OFL licenses are retained. No font download or replacement of English typography occurred. NotoSansArabic supplies Arabic-script fallback. Native linguistic review remains necessary for uncommon names and mixed punctuation.
- Back/navigation direction follows Flutter RTL; Maps and fixed semantic icons were not mirrored. Existing number formatting is preserved. Bottom navigation retains its selected icon-and-label pill and existing accessibility behavior.

## PDF: English report; Urdu rendering not certified

Report generation remains English regardless of UI language. Inter and NotoSansArabic are embedded; the child-name header selects the Arabic font and RTL for Arabic-script characters. Intended name preservation does not establish reliable shaping, bidirectional ordering or pagination for a full Urdu report.

No fully localized Urdu PDF is implemented or claimed. This audit did not visually certify Urdu PDF glyphs or multipage layout. The Urdu export UI now explains the English-report fallback. Production Urdu export needs approved report copy and visual checks for connected glyphs, mixed-script names, dates, percentages, punctuation and long/multipage content. Historical data and the report-generation algorithm are unchanged.

## QA scope

Final commands: `flutter analyze` — no issues; `flutter test` — **275 passed** (25 added localization/notification regressions). `node tool/build_localizations.cjs` passed catalog and placeholder validation.

New tests cover placeholder parity, literal-value interpolation, English/missing-message fallback, all 40 texts/order and each single-Severe-domain override under both locales. Urdu RTL at 360dp and 1×/2× covers authentication, child registration, Home, screening introduction, questionnaire controls, results, intervention, progress, settings and disabled assessment placeholders. A notification test checks Urdu payloads without owner identity. Existing English/Urdu, fake-network Referral, bottom-nav, screening, assessment and PDF regressions remain in the full suite.

These are widget/unit checks. Dialog/snackbar components inherit RTL and localize their copy, but every dialog/error/snackbar was not newly exercised interactively on Android. No new emulator build or native PDF visual verification was performed. Overflow tests do not certify all glyphs on every device or Urdu linguistic quality.

## External inputs required before production

1. Approved Urdu wording for all 40 questions, four introductions and response instructions, mapped to the unchanged IDs/version, with reviewer identity/date and approval record.
2. Approved assessment instrument, versioned Urdu wording and scoring contract; outcome/progression decisions remain separate.
3. Native Urdu review of ordinary UI, support/disclaimers, project-rubric terminology, mixed-script values, notifications, dialogs and errors; approved replacements for intentional health-sensitive English passages.
4. Approved Urdu report copy and reference renderings covering long names, mixed scripts and multiple pages. Export remains English until implemented and verified.

## Files changed

English/Urdu ARBs and generated catalog; localization delegate and generator; auth, child-registration, questionnaire and Progress presentation; assessment question presentation; shared text-field direction; notification text lookup; localization safety tests and notification regression; this file and CONTENT_REQUIREMENTS.md. Firebase, Maps, startup architecture, screening scoring/version/Severe override, assessment thresholds and branding are unchanged.
