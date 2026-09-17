import 'widgets/feedback/loading_state.dart';
import 'widgets/brand_logo.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/l10n/app_localizations.dart';
import 'core/constants/app_strings.dart';

import 'core/startup/startup_diagnostics.dart';
import 'core/theme/app_theme.dart';
import 'services/firebase_bootstrap.dart';
import 'state/app_state.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/navigation/app_shell.dart';
import 'widgets/info_card.dart';
import 'widgets/primary_button.dart';

enum StartupStatus { loading, ready, failed }

class AutismCareApp extends StatefulWidget {
  const AutismCareApp({
    super.key,
    this.state,
    this.initializeServices,
    // Measured cold native initialization reaches 17.5s on the debug emulator.
    // This bounds only essential bootstrap, not preferences or support work.
    this.startupTimeout = const Duration(seconds: 20),
    this.startupGrace = Duration.zero,
  });
  final AppState? state;
  final Future<AppState> Function()? initializeServices;
  final Duration startupTimeout;
  final Duration startupGrace;
  @override
  State<AutismCareApp> createState() => _AutismCareAppState();
}

class _AutismCareAppState extends State<AutismCareApp> {
  AppState? state, _ownedState;
  Future<AppState>? _pendingInitialization;
  bool splashDone = false,
      onboardingDone = false,
      _initializationRunning = false;
  StartupStatus startupStatus = StartupStatus.loading;
  String? setupError, lastUid;
  final navigatorKey = GlobalKey<NavigatorState>();
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  @override
  void initState() {
    super.initState();
    unawaited(initialize());
  }

  Future<AppState> _prepareServices() async {
    final prepared =
        widget.state ??
        await (widget.initializeServices ?? initializeFirebaseServices)();
    if (widget.state == null) {
      if (!mounted) {
        prepared.dispose();
        throw StateError('Startup view disposed');
      }
      _ownedState = prepared;
    }
    return prepared;
  }

  Future<AppState> _beginInitialization() async {
    try {
      final prepared = await _prepareServices();
      // The UI deadline never cancels native initialization. Adopt its eventual
      // success even when the error screen is visible; Retry shares this future.
      if (mounted) _acceptServices(prepared);
      return prepared;
    } catch (_) {
      // A failed native operation can be restarted. Only a UI deadline keeps
      // an initialization that is still pending for the next retry to await.
      _pendingInitialization = null;
      rethrow;
    }
  }

  Future<void> initialize() async {
    if (_initializationRunning || !mounted) return;
    _initializationRunning = true;
    setState(() {
      startupStatus = StartupStatus.loading;
      setupError = null;
    });
    startupLog(
      'Service bootstrap begin (${widget.startupTimeout.inSeconds}s deadline)',
    );
    try {
      // A timeout does not cancel native initialization. Retry waits on the same
      // operation, preventing overlapping default-app creation or leaked states.
      final pending = _pendingInitialization ??= _beginInitialization();
      late AppState prepared;
      try {
        prepared = await pending.timeout(widget.startupTimeout);
      } on TimeoutException {
        if (widget.startupGrace == Duration.zero) rethrow;
        startupLog('Firebase bootstrap soft deadline; bounded grace begins');
        prepared = await pending.timeout(widget.startupGrace);
      }
      if (!mounted) return;
      _acceptServices(prepared);
    } catch (error, stack) {
      startupFailure('Account service initialization', error, stack);
      if (error is! TimeoutException) _pendingInitialization = null;
      if (!mounted) return;
      setupError = startupError('Account service initialization', error);
      startupStatus = StartupStatus.failed;
    } finally {
      _initializationRunning = false;
      if (mounted) setState(() {});
    }
  }

  void _acceptServices(AppState prepared) {
    if (!mounted ||
        (identical(state, prepared) && startupStatus == StartupStatus.ready)) {
      return;
    }
    state?.removeListener(sessionChanged);
    state = prepared;
    state!.addListener(sessionChanged);
    state!.start();
    setupError = null;
    startupStatus = StartupStatus.ready;
    startupLog('Service bootstrap ready');
    sessionChanged();
  }

  void sessionChanged() {
    final uid = state?.user?.uid;
    if (lastUid != null && uid != lastUid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          navigatorKey.currentState?.popUntil((route) => route.isFirst);
        }
      });
    }
    lastUid = uid;
    if (state?.loggedIn ?? false) onboardingDone = true;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    state?.removeListener(sessionChanged);
    _ownedState?.dispose();
    super.dispose();
  }

  Widget status(
    String title,
    String message, {
    VoidCallback? retry,
    bool loading = false,
    bool logout = false,
  }) => Scaffold(
    appBar: AppBar(title: const AppText('AutiSense')),
    body: SafeArea(
      child: ScreenContent(
        children: [
          const BrandLogo(height: 160),
          InfoCard(title: title, message: message),
          if (loading) const LoadingState(),
          if (retry != null) PrimaryButton(label: 'Retry', onPressed: retry),
          if (logout)
            TextButton(
              onPressed: () async {
                try {
                  await state!.logout();
                } catch (error, stack) {
                  startupFailure('Sign out', error, stack);
                  if (mounted) {
                    messengerKey.currentState?.showSnackBar(
                      SnackBar(content: Text(startupError('Sign out', error))),
                    );
                  }
                }
              },
              child: const Text('Log out'),
            ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    Widget home;
    if (!splashDone) {
      home = SplashScreen(onComplete: () => setState(() => splashDone = true));
    } else if (startupStatus == StartupStatus.loading) {
      home = status(
        'Connecting',
        'Preparing account services...',
        loading: true,
      );
    } else if (startupStatus == StartupStatus.failed) {
      home = status(
        'Account services unavailable',
        setupError!,
        retry: initialize,
      );
    } else {
      home = ListenableBuilder(
        listenable: state!,
        builder: (context, _) {
          if (state!.authError != null) {
            return status(
              'Unable to restore your session',
              state!.authError!,
              retry: state!.retryAuth,
            );
          }
          if (!state!.authReady) {
            return status(
              'Connecting',
              'Restoring your session...',
              loading: true,
            );
          }
          if (state!.loadingParent) {
            return status(
              'Welcome',
              'Loading your parent profile...',
              loading: true,
            );
          }
          if (state!.parentError != null) {
            return status(
              'Unable to load your account',
              state!.parentError!,
              retry: state!.retryParent,
              logout: state!.loggedIn,
            );
          }
          if (state!.loggedIn) return AppShell(key: ValueKey(state!.user!.uid));
          if (!onboardingDone) {
            return OnboardingScreen(
              onComplete: () => setState(() => onboardingDone = true),
            );
          }
          return const AuthScreen();
        },
      );
    }
    // Keep the same ancestry and Navigator from the first frame. Inserting an
    // AppScope only after asynchronous setup reparented the keyed Navigator and
    // left its home route attached to the previous WidgetsApp's loading builder.
    return AppScope(
      state: state,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: messengerKey,
        debugShowCheckedModeBanner: false,
        title: 'AutiSense',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: state?.themeMode ?? ThemeMode.system,
        locale: Locale(state?.language == AppLanguage.urdu ? 'ur' : 'en'),
        supportedLocales: const [Locale('en'), Locale('ur')],
        localizationsDelegates: const [
          CareLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => Column(
          children: [
            if (Localizations.localeOf(context).languageCode == 'ur')
              Material(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Text(
                      context.tr(
                        'Some questions are currently available in English only.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: Localizations.localeOf(context).languageCode == 'ur',
                child: child!,
              ),
            ),
          ],
        ),
        home: home,
      ),
    );
  }
}
