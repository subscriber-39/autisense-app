import '../../support/services/reviewed_content_service.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import '../../widgets/language_selector.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/child_archive_action.dart';
import '../../support/widgets/notification_settings.dart';
import '../child_registration/child_registration_screen.dart';
import 'account_deletion_request.dart';

import 'package:package_info_plus/package_info_plus.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final version = PackageInfo.fromPlatform()
      .then((p) => '${p.version} (${p.buildNumber})')
      .catchError((Object _) => '1.0.0');
  final reviewedPrivacy = ReviewedContent.load()
      .then((v) => v.privacy)
      .catchError((Object _) => null);
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return ScreenContent(
      children: [
        InfoCard(
          title: state.user?.name ?? 'Parent',
          message: state.user?.email ?? '',
          icon: LucideIcons.userRound,
        ),
        const InfoCard(
          title: 'Language',
          message: 'Your language preference is saved on this device.',
          icon: LucideIcons.languages,
          child: LanguageSelector(),
        ),
        InfoCard(
          title: 'Appearance',
          message: '',
          icon: LucideIcons.palette,
          child: Wrap(
            spacing: 8,
            children: [
              for (final mode in ThemeMode.values)
                ChoiceChip(
                  label: AppText(switch (mode) {
                    ThemeMode.system => 'System',
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                  }),
                  selected: state.themeMode == mode,
                  onSelected: (_) => state.setThemeMode(mode),
                ),
            ],
          ),
        ),
        const NotificationSettings(),
        TextButton.icon(
          icon: const Icon(Icons.archive_outlined),
          label: const AppText('Archived children'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const ArchivedChildrenScreen(),
            ),
          ),
        ),
        InfoCard(
          title: 'Child profiles',
          message: 'Select a profile on Home to view that child’s records.',
          child: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ChildRegistrationScreen(),
              ),
            ),
            child: const AppText('Add child profile'),
          ),
        ),
        FutureBuilder<String?>(
          future: reviewedPrivacy,
          builder: (_, snapshot) => InfoCard(
            title: snapshot.data == null ? 'Privacy information' : 'Privacy',
            message: snapshot.data ?? 'Your account keeps your child profiles, screenings and activity records. Optional profile photos stay on this device and are never used for screening. Location is used only when you choose a nearby search. Reports are shared only when you choose to share them. Use Delete Account to prepare a deletion request.',
          ),
        ),
        FutureBuilder<String>(
          future: version,
          builder: (_, snapshot) =>
              AppText('App version: ${snapshot.data ?? 'Loading…'}'),
        ),
        const BrandLogo(height: 160),
        const InfoCard(
          title: 'About AutiSense',
          message: 'AutiSense is a screening and support app designed to help parents and caregivers understand developmental behaviors, follow guided activities, track progress, and explore referral options.\n\nAutiSense is a support and screening tool and does not provide a medical diagnosis.',
          icon: LucideIcons.heart,
        ),
        const InfoCard(
          title: 'Clinical disclaimer',
          message: AppStrings.disclaimer,
        ),
        const AccountDeletionRequest(),
        PrimaryButton(
          label: 'Log out',
          loading: busy,
          onPressed: () async {
            setState(() => busy = true);
            try {
              await state.logout();
            } catch (_) {
              if (context.mounted) {
                showComingSoon(context, 'Unable to log out. Please try again.');
              }
            } finally {
              if (mounted) setState(() => busy = false);
            }
          },
        ),
      ],
    );
  }
}
