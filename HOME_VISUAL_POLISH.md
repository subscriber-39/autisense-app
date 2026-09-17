# Home visual polish

Scope: Home presentation, Home-only child card, Home app-bar branding, and the requested shared bottom-navigation label readability adjustment. Firebase services, repositories, child selection, exercise state and navigation callbacks are unchanged.

- Compact supplied symbol plus AutiSense wordmark at app-bar scale; no Home tagline/logo block.
- Greeting uses a clearer headline/body hierarchy and more comfortable line spacing.
- Active child card has tighter padding, a smaller avatar and status chip, and an outlined 48dp secondary add-child action. The existing multi-child selector is retained.
- Routine uses a neutral surface, with depth/highlight supplied by the existing liquid CTA. Its label uses actual current-cycle completions: Start Today's Exercises / Continue Exercises. Existing support loading drives its spinner.
- Home-only metrics use larger values, stronger icons and equal caption space. Other screens' metric component is unchanged.
- Two compact Screening / Progress tiles replace the tall action list; the existing specialist destination remains a secondary action. Screening label reflects the existing active draft.
- Home has a short fade/6dp entrance; quick-action size changes animate. Existing liquid-button press feedback remains. Durations respect reduced motion.
- Inactive navigation labels are 11.5sp, semibold and higher contrast. Five tabs, selected icon-plus-label pill and touch targets remain.
- Two exercise CTA labels added to the existing localization catalog; Urdu remains subject to the existing linguistic-review requirement.

Validation: 146 Flutter tests passed, including six Home layouts at 360/390/430dp in normal mode and dark/Urdu/1.6 text with reduced motion. Native verification results recorded after final build.

Final verification: flutter analyze passed with no issues; all 146 Flutter tests passed. Android debug APK built successfully (93.1 seconds), installed with adb install -r, and launched with the existing account and child preserved. Normal/dark Home and lower cards were visually inspected at 390dp; dark Urdu RTL at 360dp and 1.6 font scale was visually inspected, including stacked metrics. No Flutter overflow or native fatal exception was logged. The first cold launch reached the existing 15-second initialization timeout; its existing Retry recovered successfully. No startup or Firebase code was changed. Emulator display/font settings and English language restored after QA. Screenshots are local ignored artifacts under .dart_tool/home-polish-*.png.
