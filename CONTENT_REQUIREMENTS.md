# Content and policy requirements

## Current AutiSense client baseline

The client-supplied English questionnaire is now bundled as `autisense_screening_10x4_v1`: 10 each Social/Speech/Cognitive/Motor, 40 total. Exact introductions, text, reverse items and project-defined 0–10 bands are documented in [CLIENT_RECONCILIATION_UPDATE.md](CLIENT_RECONCILIATION_UPDATE.md). This supersedes earlier screening-placeholder wording and 15/domain planning; it does not validate the instrument clinically or approve the separate behavioral assessment thresholds below.

The supplied AutiSense logo is installed without redraw/recoloring. Authoritative Urdu screening translations have **not** been supplied: all 40 questions and four intros have explicit English, review-required Urdu placeholders. No final clinical translation is claimed. The current screening age baseline includes ages 2 through 6 (before the seventh birthday).

This build is a screening/support prototype. It is not clinically validated, a treatment replacement, or evidence of therapeutic efficacy. No therapy videos, validated reflection questions, or medical outcome policy were supplied.

## Materials needed

1. **Exercise/video library:** licensed, clinician-reviewed videos; accessible captions/transcripts; speaker/content permissions; target age/population; contraindications and supervision guidance; approved HTTPS delivery URLs (Firebase Storage download URLs are supported by the video player). No video is bundled or uploaded as clinical material.
2. **Exercise metadata:** stable IDs, approved titles, four domain assignments, estimated duration, instructions, language, accessibility information, content version and review provenance. Provide exactly 15 day entries with 2–4 items per day.
3. **Phase mapping:** which versioned program belongs to each phase, whether a program is suitable for a particular child, and who approves that decision. The app does not infer suitability from an unvalidated screening score.
4. **Behavioral assessment:** a licensed/approved question set and version, domain assignment, baseline timing and administration guidance, missing-answer policy and scoring interpretation. Current development content contains 10 original placeholder questions, two each for Speech, Motor, Cognitive, Social and Emotional Regulation, scored 0–3. No validation is claimed.
5. **Progression policy:** an approved next-cycle and phase-upgrade specification. Current progression strategy supports the same phase only; the UI never automatically starts a cycle or upgrades a phase.
6. **Outcome thresholds:** supervisor reconciliation of the SRS overlap below, denominator/baseline rules, inclusive/exclusive boundaries, treatment of zero baseline, and approval/version records.
7. **Privacy policy:** final owner/legal-approved copy, organization/contact details, retention periods, child-data consent, deletion/export rights, Firebase/offline-cache disclosure, directory location processing and report-sharing guidance. The settings text is explicitly a policy draft, not a final legal policy.
8. **Referral service:** Google Cloud billing/API setup and restricted platform keys, plus an authenticated Places proxy deployment. Directory listings are not app-endorsed doctors; provide any approved specialty wording and disclaimer copy.
9. **Production report fonts/localization:** Inter and Noto Sans Arabic are now bundled with OFL licenses and embedded in reports. Urdu UI translations are explicitly development material. Approved translations, full Urdu report layout, and physical-device/font shaping QA remain required.

## SRS outcome wording — unresolved

The user supplied these SRS values:

- Improved: score increased by **15% or more**.
- Stable: score is **within 15% of the previous score**.
- No Improvement: score **decreased, or improvement/change is below 5%**.

These overlap, especially from 0% to below +5%, negative changes, and the inclusive +15% boundary. This implementation does **not** claim to reconcile the SRS.

`assets/support/outcome_policy.json` is disabled and marked **pending supervisor approval**. Default builds save totals/domain scores and calculate comparisons but assign no outcome. Percentage delta is `(current total - previous comparable total) / previous total * 100`; no comparable baseline or a zero previous total yields an unavailable percentage, never division by zero or an invented percentage. Questionnaire screening scores are not comparable assessment baselines.

Only a debug build explicitly configured with both `--dart-define=AUTISENSE_ASSESSMENT_MODE=development` and `--dart-define=ALLOW_DEVELOPMENT_ASSESSMENT_THRESHOLDS=true` uses the user-authorized deterministic **development assumption**. `ALLOW_DEVELOPMENT_CONTENT` alone does not enable it:

The flag is additionally guarded by `kDebugMode`, so profile/release builds cannot activate this assumption.

| Percentage delta | Development label |
| --- | --- |
| >= +15% | Improved |
| >= +5% and < +15% | Stable |
| < +5% | No Improvement |

This is **not SRS-confirmed or clinically validated**. It does not enable automatic progression. A manual same-phase demo-cycle button can be shown after an Improved/Stable development reflection. No Improvement offers neutral professional-support information rather than medical advice or an endorsed clinician.

## Installing reviewed exercise content

Using a trusted administrative process, publish a catalog for each owning child at:

`parents/{parentId}/children/{childId}/exercise_content/phase-{phaseLevel}`

Parents can read this catalog but cannot publish or edit it from the client. Required shape:

```text
approved: true
version: <reviewed content version>
days: {
  "1": [<2 to 4 exercise objects>],
  ...
  "15": [<2 to 4 exercise objects>]
}
```

Each exercise object contains `id`, `title`, `domain`, `description`, `minutes`, `videoUrl` (HTTPS or null for an approved non-video activity), and `development: false`. IDs use letters, digits, underscores or hyphens and are unique within a day. The `days` object is a map, not nested arrays, because Firestore does not support arrays directly inside arrays. The client validates all 15 day entries before creating a cycle and copies the content into an immutable cycle snapshot so later catalog changes do not rewrite history.

Development mode instead generates four clearly marked placeholder cards per day with no video URL. Enabling demo mode is not approval to use those cards as therapy.

Approved assessment instruments require a versioned content/validation migration before release; replacing question text in-place would make historical comparisons misleading. Likewise, approving a threshold policy alone does not validate the current placeholder questions.

## Phase 5 reviewed-content adapter

`assets/support/reviewed_content.json` has `schemaVersion: 1` and optional `assessment`, `privacy`, and `progression` sections (all currently null). Missing assessment content keeps placeholder questions clearly labeled and saving disabled outside an explicitly enabled debug build.

An assessment section requires `approvalStatus: "approved"`, nonempty `reviewedBy`, a new nonempty `version` of at most 80 characters (not `development-v1`), and exactly 10 `questions`. Each question is `{ "domain": "Speech", "text": "<reviewed text>" }`; order must be two each for Speech, Motor, Cognitive, Social, Emotional Regulation. The existing 0–3 answer scale and total out of 30 remain the adapter contract. Any different instrument requires an explicit scoring/schema/test migration. Saved records retain the instrument version; comparisons only use the same version.

Before enabling a reviewed instrument, publish the prepared Phase 5 Firestore rules and use a trusted administrator to create the matching child-owned `exercise_content/assessment` registry with `approved: true` and that `version`. Client registry writes remain forbidden. Approval metadata is an operator declaration, not evidence of clinical validation.

A privacy section requires `approvalStatus: "approved"`, nonempty `version`, and nonempty `text`; Settings displays that copy. A progression section only accepts `approvalStatus: "approved"`, `strategy: "manual-same-phase"`, and `automatic: false`. Other progression contracts fail visibly until implemented and reviewed. Outcome thresholds remain separately configured in `outcome_policy.json`, **pending supervisor approval**, with the exact SRS overlap and debug-only assumption documented above and in PHASE_4.md.

For UI translations edit `lib/l10n/app_en.arb` / `app_ur.arb` and run `node tool/build_localizations.cjs`. English source strings are stable message keys in this gettext-style ARB equivalent. `@@englishFallbackKeys` identifies untranslated catalog entries. Clinical translations must be supplied and reviewed separately; the Urdu banner stays visible until that review is deliberately completed.


Assessment safety audit update (2026-09-10): ALLOW_DEVELOPMENT_CONTENT alone no longer enables example outcome thresholds. They require a debug build plus AUTISENSE_ASSESSMENT_MODE=development and ALLOW_DEVELOPMENT_ASSESSMENT_THRESHOLDS=true. Client-review is the default mode; examples remain unapproved and automatic advancement remains disabled. See [ASSESSMENT_POLICY_STATUS.md](ASSESSMENT_POLICY_STATUS.md) for the current authoritative configuration and approval requirements.


## Urdu localization audit — September 10, 2026

See [URDU_LOCALIZATION_STATUS.md](URDU_LOCALIZATION_STATUS.md) for current coverage, fallbacks and QA limits. All 40 authoritative English questionnaire items and four domain introductions still require client/supervisor-approved Urdu wording keyed to their existing IDs/version. Assessment questions remain English and unapproved; placeholder saving remains disabled by default. Ordinary UI translations are draft copy pending native linguistic review, not clinically approved content. PDF export remains English; full Urdu shaping/RTL/pagination is not certified. No client APK was rebuilt in this audit.
