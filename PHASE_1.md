# Phase 1 implementation

The existing Flutter project now uses Material 3, the requested healthcare palette and Roboto. Android configuration and package dependencies were not edited.

## Architecture

`main.dart` starts `AutismCareApp` in `app.dart`. The root owns an `AppState` ChangeNotifier, exposed through `AppScope`. It switches from a cancellable two-second splash to onboarding, then between authentication and the navigation shell based on session state. The five tabs use an IndexedStack; child registration is a single pushed route returning an immutable ChildProfile.

AppState stores language, demo user, child profiles and selected child. The read-only child list and IDs support multiple profiles. Logout clears personal session data while preserving language. Restart clears all in-memory state. AuthService is injectable; DemoAuthService validates no credentials and stores no passwords. Authentication forms perform UI validation before calling it and handle loading/errors.

## Working

- Splash, three onboarding pages, indicators, Skip, Continue and Get Started.
- Session-level English/Urdu preference. UI remains English; Urdu translation is deferred.
- Login/register toggle, inline validation, password visibility, password-recovery explanation and clinical disclaimer.
- Dashboard, child selection, add-child action, quick actions and journey status.
- Two-step child registration, DOB picker, age display, required demographic/history fields, 300-character optional medical notes, back navigation and in-memory submission.
- Ages 2 through 5 means at least 24 months and less than 72 months. Age uses completed calendar months.
- Camera/gallery UI placeholders, screening overview, empty progress metrics/chart, referral map placeholder and settings/logout.

## Validation

- flutter analyze: no issues.
- flutter test: all 6 tests pass (authentication/navigation/logout, registration validation, complete child form and Back preservation, narrow viewport with larger text, age boundaries, multiple-profile state).
- flutter run -d emulator-5554 --debug --no-resident: debug APK built, installed and launched on the Android 16 emulator.

## Created files

- lib/app.dart
- lib/core/constants/app_strings.dart
- lib/core/theme/app_colors.dart
- lib/core/theme/app_theme.dart
- lib/models/child_profile.dart
- lib/services/auth_service.dart
- lib/state/app_state.dart
- lib/screens/splash/splash_screen.dart
- lib/screens/onboarding/onboarding_screen.dart
- lib/screens/auth/auth_screen.dart
- lib/screens/navigation/app_shell.dart
- lib/screens/home/home_screen.dart
- lib/screens/child_registration/child_registration_screen.dart
- lib/screens/screening/screening_screen.dart
- lib/screens/progress/progress_screen.dart
- lib/screens/referral/referral_screen.dart
- lib/screens/settings/settings_screen.dart
- lib/widgets/app_text_field.dart
- lib/widgets/primary_button.dart
- lib/widgets/info_card.dart
- lib/widgets/language_selector.dart
- test/app_state_test.dart
- PHASE_1.md

## Modified files

- lib/main.dart
- test/widget_test.dart

## Phase 2 / later

Connect real authentication and secure per-user persistence; implement full Urdu localization, profile photo capture/upload, the screening questionnaire and clinically reviewed scoring, intervention exercises and recorded progress. Firebase, TFLite, Maps/Places, notifications and PDF remain unintegrated and should be added only in their approved phases.
