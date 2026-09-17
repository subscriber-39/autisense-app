# AutiSense design system

The client AutiSense logo is now authoritative and integrated without redraw/recoloring. The Phase 5 component architecture remains; current client tokens are navy `#1F4E6E`, action blue `#315EFB`, canvas `#F5F7FB`, text `#172033`, secondary text `#697386`, white `#FFFFFF`, border `#E4E8F0`. Earlier token values below describe the Phase 5 baseline and are superseded by these values. The selected navigation surface now encloses icon and label together, with a stable per-scale height and 160 ms reduced-motion-aware animation. See `CLIENT_RECONCILIATION_UPDATE.md` for supplied artwork, crop and native icon/splash generation.

## Tokens

| Element | Specification |
| --- | --- |
| Primary / accent | `#1F4E79` / `#2E75B6` |
| Teal | `#237B78`, used for secondary accents and data |
| Light canvas / ink | `#F5F7FA` / `#183047` |
| Dark canvas / surface | `#101D29` / `#192B3B`; lighter blue/teal foregrounds |
| Status colors | Muted green, amber and red; pair every status with words/icons |
| Gradient | Accent blue to primary blue on primary actions; faint primary-container tint on feature cards |
| Spacing | 4 / 8 / 12 / 16 / 24 / 32 dp; 20 dp screen gutters; content width capped at 680 dp |
| Radius | 18 dp actions/inputs; 24 dp cards; 26 dp navigation; 28 dp sheet tops |
| Shadow | Low-opacity, soft 24 dp blur; no fake 3D or expensive full-screen blur |
| Touch targets | At least 48 dp for actions; primary action height at least 54 dp; wrapping labels |

## Typography

Inter is the primary face; Noto Sans Arabic supplies Urdu glyphs. Both fonts and their SIL Open Font License files are bundled under `assets/fonts`, so the app and PDF generator never download fonts at runtime. Source: [Google Fonts repository](https://github.com/google/fonts), `ofl/inter` and `ofl/notosansarabic`.

Display 34/1.15, H1 27/1.25, H2 23/1.3, H3 20/1.35, title 16/1.4, body 16 or 14/1.55, caption 12/1.5, button 15/1.4. Headings have restrained negative letter spacing. Native text scaling remains enabled; metric rows switch to a single column at large scales. Urdu linguistic review and mixed-script PDF QA remain required.

## Components

- `PrimaryLiquidButton`: blue gradient, subtle highlight edge/shadow, 0.97 press scale, selection haptic, disabled and inline-loading states. `PrimaryButton` delegates to it, preserving existing call sites.
- `SecondaryButton` / `IconActionButton`: outlined hierarchy and labeled tonal icon actions.
- `GlassCard`: layered opaque surface with a subtle tint, border and shadow. Its internal Material ensures visible ink responses and valid ListTile painting.
- `SectionCard`, `MetricCard`, `ChildProfileCard`: reusable content layouts; the child selector is a safe-area bottom sheet.
- `AppBottomNav`: existing five destinations in a rounded floating surface; Material's animated indicator; reduced-motion support; fewer visible labels at large text sizes while semantics retain every destination.
- `LoadingState`, `EmptyState`, `showAppFeedback`: branded progress/skeleton lines, contextual empty state/CTA and semantic feedback categories.

Icons use Lucide through `lucide_icons_flutter`; unavoidable platform-native controls may retain their native icons. Do not add another app icon library. Decorative icons do not substitute for visible labels.

## Motion and accessibility

Press and navigation motion use 160 ms transitions and consult `MediaQuery.disableAnimations`. Route transitions use a restrained fade/vertical movement. No looping decorative animation, flashing status, or game-like reward treatment is added. Light/dark text contrast is tested; progress values remain numeric for screen readers. Charts include numeric histories and axis labels so color and canvas drawing are not the sole information source.

## Localization workflow

`lib/l10n/app_en.arb` and `app_ur.arb` are the source catalogs. A Flutter `LocalizationsDelegate` loads a generated Dart lookup table; English source messages are stable gettext-style keys. This is an ARB-backed equivalent to generated `gen-l10n` accessors, chosen to migrate the existing screen APIs without changing stored data. `AppText` and `context.tr` are the rendering boundary; dates/numbers use `intl` and Material locale formatting.

Run `node tool/complete_l10n_catalog.cjs` after adding static display copy, then `node tool/build_localizations.cjs` and `dart format lib/core/l10n/catalog.g.dart`. The completion tool preserves reviewed entries, adds missing English fallback entries, and lists them in `@@englishFallbackKeys`. All Urdu translations are development copy pending linguistic review. Clinical question text stays in English unless approved versioned translations are supplied. Never translate stored enum keys, record IDs or arbitrary user names.

Language and theme preferences are stored locally, independent of child records. Urdu activates RTL through Flutter's localization delegates and displays an explicit review notice. Final clinical translations, terminology review and full Urdu PDF verification are handoff items.
