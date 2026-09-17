import 'package:autism_care_app/widgets/navigation/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:autism_care_app/app.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';
import 'package:autism_care_app/core/design/app_motion.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/widgets/buttons/primary_liquid_button.dart';
import 'package:autism_care_app/widgets/feedback/loading_state.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/assessment_service.dart';
import 'package:autism_care_app/support/services/notification_service.dart';
import 'package:autism_care_app/support/services/reviewed_content_service.dart';

import 'fakes.dart';
import 'phase_four_test.dart' show cycleFixture;

Widget host(
  Widget child, {
  bool dark = false,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('ur')],
  localizationsDelegates: const [
    CareLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    zones.initializeTimeZones();
  });
  for (final dark in [false, true]) {
    test(
      'Theme ${dark ? 'dark' : 'light'} body contrast and bundled fonts',
      () {
        final theme = dark ? AppTheme.dark : AppTheme.light,
            a = (dark ? AppTheme.dark : AppTheme.light).colorScheme.onSurface
                .computeLuminance(),
            b = (dark ? AppTheme.dark : AppTheme.light).colorScheme.surface
                .computeLuminance();
        expect(
          (a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05)),
          greaterThan(4.5),
        );
        expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
        expect(
          theme.textTheme.bodyMedium!.fontFamilyFallback,
          contains('NotoSansArabic'),
        );
      },
    );
  }
  testWidgets(
    'Liquid button supports activation, disabled and loading states',
    (tester) async {
      var count = 0;
      await tester.pumpWidget(
        host(PrimaryLiquidButton(label: 'Continue', onPressed: () => count++)),
      );
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(count, 1);
      await tester.pumpWidget(
        host(const PrimaryLiquidButton(label: 'Continue')),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.pumpWidget(
        host(
          PrimaryLiquidButton(
            label: 'Continue',
            loading: true,
            onPressed: () => count++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );
  testWidgets('Reduced motion disables press transition duration', (
    tester,
  ) async {
    Duration? duration;
    await tester.pumpWidget(
      host(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              duration = AppMotion.duration(context);
              return const PrimaryLiquidButton(label: 'Continue');
            },
          ),
        ),
      ),
    );
    expect(duration, Duration.zero);
  });
  testWidgets('Urdu copy and RTL are supplied by the ARB delegate', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const AppText('Sign In'), locale: const Locale('ur')),
    );
    await tester.pumpAndSettle();
    expect(find.text('سائن اِن'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(AppText))),
      TextDirection.rtl,
    );
    expect(
      const CareLocalizations(Locale('ur')).text('Hello, Aisha'),
      'السلام علیکم، Aisha',
    );
  });
  testWidgets('Loading state has an accessible label', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(const LoadingState()));
    expect(find.bySemanticsLabel('Loading'), findsWidgets);
    semantics.dispose();
  });
  test('Appearance and locale preferences survive a new app state', () async {
    final state = testState();
    state.setLanguage(AppLanguage.urdu);
    state.setThemeMode(ThemeMode.dark);
    await flush();
    final restored = testState();
    await restored.restorePreferences();
    expect(restored.language, AppLanguage.urdu);
    expect(restored.themeMode, ThemeMode.dark);
    state.dispose();
    restored.dispose();
  });
  for (final dark in [false, true]) {
    testWidgets(
      'Small phone, large text, ${dark ? 'Urdu dark' : 'English light'} Home and navigation',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final store = FakeFirestoreService()
          ..children['parent-a/child-a'] = testChild();
        final state = testState(
          auth: FakeAuthService(current: parent),
          store: store,
        );
        state.setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
        if (dark) state.setLanguage(AppLanguage.urdu);
        await tester.pumpWidget(AutismCareApp(state: state));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.byType(CareNavItem), findsNWidgets(5));
        expect(tester.takeException(), isNull);
        for (final index in [2, 3, 4, 0]) {
          await tester.tap(find.byType(CareNavItem).at(index));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        state.dispose();
        await tester.pumpAndSettle();
      },
    );
  }
  test('Reviewed materials reject ambiguous or unapproved content', () {
    expect(
      ReviewedContent.fromMap({'schemaVersion': 1}).assessmentApproved,
      isFalse,
    );
    expect(
      () => ReviewedContent.fromMap({
        'schemaVersion': 1,
        'assessment': {'approvalStatus': 'pending'},
      }),
      throwsFormatException,
    );
    expect(
      () => ReviewedContent.fromMap({
        'schemaVersion': 1,
        'progression': {
          'approvalStatus': 'approved',
          'strategy': 'automatic-upgrade',
          'automatic': true,
        },
      }),
      throwsFormatException,
    );
  });
  test('Reviewed questions keep version and fixed domain contract', () {
    final content = ReviewedContent.fromMap({
      'schemaVersion': 1,
      'assessment': {
        'approvalStatus': 'approved',
        'reviewedBy': 'Test reviewer',
        'version': 'reviewed-test-v1',
        'questions': List.generate(
          10,
          (i) => {
            'text': 'Review fixture ${i + 1}',
            'domain': assessmentDomains[i ~/ 2],
          },
        ),
      },
    });
    expect(content.assessmentApproved, isTrue);
    expect(content.questions.length, 10);
    final score = AssessmentService().score(
      'cycle-1',
      List.filled(10, 2),
      DateTime(2026),
      version: content.assessmentVersion!,
    );
    expect(score.version, 'reviewed-test-v1');
    expect(score.total, 20);
  });
  group('Native notification orchestration', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];
    var permission = true;
    setUp(() {
      calls.clear();
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      permission = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'initialize' => true,
              'areNotificationsEnabled' => permission,
              'requestNotificationsPermission' => permission,
              _ => null,
            };
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final futureDay = DateTime.now().toUtc().add(const Duration(days: 2));
    SupportNotifications service() => SupportNotifications(
      zoneLookup: () async => 'UTC',
      clock: () =>
          DateTime.utc(futureDay.year, futureDay.month, futureDay.day, 10),
    );
    SupportSnapshot data({bool enabled = true, int hour = 19}) =>
        SupportSnapshot(
          cycles: [
            cycleFixture(
              zone: 'UTC',
              start: futureDay.toIso8601String().split('T').first,
            ),
          ],
          preferences: NotificationPreferences(daily: enabled, hour: hour),
        );
    test(
      'Disabled notifications cancel without requesting permission',
      () async {
        await service().refresh(
          'owner/child',
          data(enabled: false),
          const AssessmentOutcomeClassifier(),
        );
        expect(calls.map((c) => c.method), contains('cancelAll'));
        expect(
          calls.any(
            (c) =>
                c.method == 'requestNotificationsPermission' ||
                c.method == 'zonedSchedule',
          ),
          isFalse,
        );
      },
    );
    test('Denied permission cancels schedules', () async {
      permission = false;
      final notices = service();
      expect(await notices.requestPermission(), isFalse);
      await notices.refresh(
        'owner/child',
        data(),
        const AssessmentOutcomeClassifier(),
      );
      expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);
      expect(calls.last.method, 'cancelAll');
    });
    test('Explicit permission grant is returned without scheduling', () async {
      expect(await service().requestPermission(), isTrue);
      expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);
    });
    test(
      'Account cleanup survives an immediately queued replacement',
      () async {
        final notices = service();
        await notices.refresh(
          'first/child',
          data(),
          const AssessmentOutcomeClassifier(),
        );
        calls.clear();
        await Future.wait([
          notices.cancel(),
          notices.refresh(
            'second/child',
            data(),
            const AssessmentOutcomeClassifier(),
          ),
        ]);
        final methods = calls.map((c) => c.method).toList();
        expect(
          methods.indexOf('cancelAll'),
          lessThan(methods.indexOf('zonedSchedule')),
        );
        final args =
            calls.lastWhere((c) => c.method == 'zonedSchedule').arguments
                as Map;
        expect(args['payload'], anyOf(isNull, isEmpty));
        expect(args['body'].toString(), isNot(contains('second')));
      },
    );
    test('Timezone refresh reuses the same notification ID', () async {
      var zone = 'UTC';
      final notices = SupportNotifications(
        zoneLookup: () async => zone,
        clock: () =>
            DateTime.utc(futureDay.year, futureDay.month, futureDay.day, 10),
      );
      await notices.refresh(
        'owner/child',
        data(),
        const AssessmentOutcomeClassifier(),
      );
      zone = 'Europe/London';
      await notices.refresh(
        'owner/child',
        data(),
        const AssessmentOutcomeClassifier(),
      );
      final schedules = calls
          .where((c) => c.method == 'zonedSchedule')
          .map((c) => c.arguments as Map)
          .toList();
      expect(schedules.map((a) => a['id']).toSet(), {1});
      expect(schedules.last['timeZoneName'], 'Europe/London');
    });
    test(
      'Urdu reminders use saved UI locale without adding personal data',
      () async {
        SharedPreferences.setMockInitialValues({'care.language': 'ur'});
        await service().refresh(
          'owner/child',
          data(),
          const AssessmentOutcomeClassifier(),
        );
        final args =
            calls.firstWhere((c) => c.method == 'zonedSchedule').arguments
                as Map;
        const copy = CareLocalizations(Locale('ur'));
        expect(args['title'], copy.text('Your daily routine'));
        expect(
          args['body'],
          copy.text('Open AutiSense to review unfinished activities.'),
        );
        expect(
          args['body'],
          isNot('Open AutiSense to review unfinished activities.'),
        );
        expect(args['body'].toString(), isNot(contains('owner/child')));
      },
    );
    test('Time updates reuse the daily ID and logout cancels', () async {
      final notices = service();
      await notices.refresh(
        'owner/child',
        data(),
        const AssessmentOutcomeClassifier(),
      );
      await notices.refresh(
        'owner/child',
        data(hour: 21),
        const AssessmentOutcomeClassifier(),
      );
      final scheduled = calls
          .where((c) => c.method == 'zonedSchedule')
          .toList();
      expect(scheduled.length, 2);
      expect(scheduled.map((c) => (c.arguments as Map)['id']).toSet(), {1});
      expect(
        (scheduled.last.arguments as Map)['scheduledDateTime'],
        contains('21:00'),
      );
      await notices.cancel();
      expect(calls.last.method, 'cancelAll');
    });
    test('Logout wins over queued refresh', () async {
      final notices = service();
      await Future.wait([
        notices.refresh(
          'owner/child',
          data(),
          const AssessmentOutcomeClassifier(),
        ),
        notices.cancel(),
      ]);
      expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);
    });
  });
}
