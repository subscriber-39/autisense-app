import '../../state/app_state.dart';
import '../../widgets/navigation/app_bottom_nav.dart';

import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../home/home_screen.dart';
import '../screening/screening_screen.dart';
import '../progress/progress_screen.dart';
import '../referral/referral_screen.dart';
import '../settings/settings_screen.dart';
import '../../support/widgets/support_scope.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      AppScope.of(context).recordAppOpen();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  int index = 0;
  static const labels = [
    'Home',
    'Screening',
    'Progress',
    'Referral',
    'Settings',
  ];
  @override
  Widget build(BuildContext context) => SupportHost(
    child: Scaffold(
      appBar: AppBar(
        title: index == 0
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/branding/autisense_mark.png',
                      width: 38,
                      height: 32,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    'AutiSense',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.6,
                    ),
                  ),
                ],
              )
            : AppText(labels[index]),
      ),
      body: SafeArea(
        child: IndexedStack(
          index: index,
          children: [
            HomeScreen(onNavigate: (value) => setState(() => index = value)),
            ScreeningScreen(
              onNavigate: (value) => setState(() => index = value),
            ),
            ProgressScreen(
              onNavigate: (value) => setState(() => index = value),
            ),
            ReferralScreen(active: index == 3),
            const SettingsScreen(),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        index: index,
        onChanged: (value) => setState(() => index = value),
      ),
    ),
  );
}
