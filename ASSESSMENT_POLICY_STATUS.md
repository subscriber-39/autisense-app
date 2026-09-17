# Assessment and phase-progression policy status

Audited September 10, 2026. This describes the behavioral reflection feature, not the separate 40-question screening rubric. No clinical validation is claimed.

## Calculation and comparison

`AssessmentService.score` requires exactly 10 integer answers, each 0–3 (Not yet, Sometimes, Often, Always). `BehavioralAssessment` sums them to 0–30. Consecutive pairs form five 0–6 domain totals: Speech, Motor, Cognitive, Social, Emotional Regulation. There is no weighting, reverse scoring or medical severity band in this assessment algorithm.

Comparison uses a prior assessment with the same version: current total minus previous total; percentage change is `100 * (current - previous) / previous`. No comparable version, missing previous assessment, or a zero previous total gives no percentage classification. Baseline uses record ID `baseline`; post-cycle records use the cycle ID. The result screen compares to an earlier record; the controller selects the last prior same-version record in repository chronological order. No screening score is substituted as a baseline.

The Progress chart displays recorded totals over time with each date/version listed; it does not classify improvement. Its 0/15/30 axis ticks are scale labels, not outcome thresholds. PDF export lists totals/domains/versions and states that automatic progression is not applied. Different instrument versions may appear together historically; only same-version records are compared for percentage outcomes.

## Approval and defaults

`assets/support/outcome_policy.json` is disabled, with `approvalStatus: pending supervisor approval`, empty policy version and null active thresholds. No client/supervisor-approved threshold policy is installed. The SRS wording overlaps: improvement >=15%; stable within 15%; no improvement decreased or change below 5%. This audit does not resolve those overlaps.

The current client-review/default loader produces an unconfigured classifier. Assessment results say **Outcome policy pending supervisor approval** and **No outcome has been assigned. Scores are saved without automatic progression.** They do not label the child Improved, Stable or No Improvement. Outcome-triggered notification logic is also inactive without a configured policy.

Outcome wording is confined to `assessment_screen.dart`: the three labels appear in the explicitly labelled development-assumption message, or a configured-policy message that still disclaims diagnosis and automatic progression. Its professional-support card depends on No Improvement. `exercise_screen.dart` states that policy approval is pending and upgrades are not automatic. `progress_screen.dart` says activity records/reflections are not clinical measures of improvement. The historical **Phase Upgraded** milestone reflects an already-recorded phase >1; it does not cause advancement. PDF assessment sections contain numeric records/disclaimers, not these outcome labels.

Separate content gate: `assets/support/reviewed_content.json` currently has `assessment: null`. The ten shipped reflection questions are development placeholders, not approved assessment content. Existing records remain readable, but new placeholder submissions remain disabled by default. Completion/persistence is tested using an explicitly reviewed-content fixture; this does not approve or activate the shipped questions. Installing approved question content does not itself enable classification or progression.

## Development examples

The old broad `ALLOW_DEVELOPMENT_CONTENT` flag no longer enables outcome thresholds. Examples now require ALL of:

- Debug build (`kDebugMode`); profile/release reject examples.
- `AUTISENSE_ASSESSMENT_MODE=development` (default is `client-review`).
- `ALLOW_DEVELOPMENT_ASSESSMENT_THRESHOLDS=true` (default false).

`client-review`, `production` and unknown modes reject example activation even if the example opt-in is true. Placeholder content retains its existing separate opt-in; no exercise/content gate was weakened.

Examples remain: Improved >=+15%; Stable >=+5% and <+15%; No Improvement <+5%. They are unapproved development assumptions, not an SRS reconciliation or clinical interpretation. Locations: `AssessmentOutcomeClassifier.load` in `lib/support/services/assessment_service.dart`, the inactive `developmentAssumption` metadata in `assets/support/outcome_policy.json`, historical boundary fixtures in `test/phase_four_test.dart`, and PHASE_4.md/CONTENT_REQUIREMENTS.md. The asset parser refuses a development-prefixed version even if someone changes its approval metadata to approved. Direct constructor fixtures remain available to unit tests; runtime loading uses the guarded configuration.

## Phase behavior and history

Automatic advancement is **OFF**. There is no automatic cycle-creation callback on assessment save. `FirebaseSupportRepository.assess` creates the deterministic assessment document in a transaction only if absent; it does not write cycles/phases. `start` carries forward `previous.phaseLevel` (initially 1). `SamePhaseProgression` returns the current phase or null, never an increment. The only qualifying example action is a user-pressed **Start next same-phase demo cycle** button. Reviewed progression metadata only accepts manual-same-phase with `automatic: false`; enabling outcome classification alone cannot turn on automatic progression.

The schedule remains 15 days. Post-cycle assessment unlocks on calendar day 16 or completion of day 15 under the existing rules. Historical assessment records are not migrated, rewritten or classified into stored outcomes. Parent/child Firestore paths and rules are unchanged. Screening Severe/referral logic is independent and unchanged.

## Required external decisions

The client/supervisor must supply a reviewed, versioned question set and scoring-direction contract, and explicitly reconcile mutually exclusive outcome boundaries, equality cases, declines, percentage denominator and zero/missing baseline handling. Record approver, approval date and policy version before implementing the approved contract. The existing loader's local approval metadata is an operator declaration, not evidence of clinical validation.

Any future phase change additionally requires a separately approved progression policy (eligibility, referral exclusions, limits, consent/manual review and history/version behavior), implementation and safety tests. Approval of thresholds alone must not be treated as authorization to enable automatic advancement. No such policy is currently installed.

## Validation

`flutter analyze`: no issues. `flutter test`: 250 passed (eight new safety tests). Added tests cover the build-mode/flag matrix, rejected development-as-approved metadata, saving reviewed fixture answers without classification or a new cycle, and historical score/chart display. Existing cycle, comparison, notification, PDF and screening/referral regressions passed. Firestore implementation/rules are unchanged; no live writes or deployment were performed. Tests do not write live account data.

This audit updates source/tests/documentation only. The previously built Maps review APK predates this additional configuration isolation and has not been rebuilt by this audit.

Additional compiled-flag regression: the bundled-policy test passed with both `ALLOW_DEVELOPMENT_CONTENT=true` and `ALLOW_DEVELOPMENT_ASSESSMENT_THRESHOLDS=true` while `AUTISENSE_ASSESSMENT_MODE=client-review`; no classifier was activated.
