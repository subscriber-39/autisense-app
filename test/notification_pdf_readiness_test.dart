import 'dart:convert';

import 'package:flutter/material.dart';

import 'phase_five_test.dart' show host;
import 'phase_four_test.dart' show MemorySupportRepository;
import 'fakes.dart';

import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/support/widgets/support_scope.dart';
import 'package:autism_care_app/support/widgets/notification_settings.dart';
import 'package:autism_care_app/screens/progress/progress_screen.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import 'client_reconciliation_test.dart' show rubricFixture;
import 'build7_ml_test.dart' show newMLSession, fixtureDomainResult;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  CareReport report(ScreeningSession session) => CareReport(
    childName: 'Test child',
    screenings: [session],
    support: const SupportSnapshot(),
    createdAt: DateTime(2026, 9, 10),
  );
  for (var domain = 0; domain < 4; domain++) {
    test('PDF Severe referral is independent for domain $domain', () {
      final session = newMLSession(List.filled(4, 0)..[domain] = 8);
      final lines = CareReport(
        childName: 'Test child',
        screenings: [session],
        results: [fixtureDomainResult(session)],
        support: const SupportSnapshot(),
        createdAt: DateTime(2026, 11, 11),
      ).lines.join('\n');
      expect(lines, contains(CareReport.referralGuidance));
      expect(lines, isNot(contains('autisense_screening_10x4_v1')));
      expect('/10'.allMatches(lines).length, 4);
      expect(lines, isNot(contains('combined output')));
      for (final forbidden in [
        '/15',
        '/60',
        '70/30',
        'Model output confidence:',
      ]) {
        expect(lines, isNot(contains(forbidden)));
      }
    });
  }
  test('Historical report preserves version and score without guessing denominator or completion date', () {
    final historical = ScreeningSession(
      sessionId: 's',
      childId: 'c',
      parentId: 'p',
      startedAt: DateTime(2025),
      questionnaireVersion: 'historical-v1',
      isComplete: true,
      totalScore: 42,
      provisionalSeverity: 'Moderate',
    );
    final lines = report(historical).lines.join('\n');
    expect(lines, isNot(contains('historical-v1')));
    expect(lines, contains('Recorded score: 42'));
    expect(lines, contains('Recorded result: Moderate'));
    expect(lines, contains('Screening date: Not recorded'));
    expect(lines, isNot(contains('/40')));
    expect(lines, isNot(contains('Project screening rubric -')));
  });
  test('Repeated PDF exports deliver valid bytes and dated private filename to share platform', () async {
    const channel = MethodChannel('net.nfet.printing');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return 1;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final service = ReportService();
    final data = report(rubricFixture([0, 0, 0, 0]));
    await service.share(data);
    await service.share(data);
    expect(calls.length, 2);
    for (final call in calls) {
      expect(call.method, 'sharePdf');
      final args = call.arguments as Map;
      expect(args['name'], 'AutiSense_Screening_Report_2026-09-10.pdf');
      expect(
        ascii.decode((args['doc'] as Uint8List).take(5).toList()),
        '%PDF-',
      );
    }
    await service.share(data, isAuthorized: () => false);
    expect(calls.length, 2);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => 0);
    await expectLater(service.share(data), throwsStateError);
  });
  for (final language in ['en', 'ur']) {
    for (final dark in [false, true]) {
      testWidgets(
        'Settings and report $language dark=$dark at 360dp with large text',
        (tester) async {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final store = FakeFirestoreService()
            ..children['parent-a/child-a'] = testChild();
          final app = await signedInState(store: store);
          final controller = SupportController(
            repository: MemorySupportRepository(),
            parentId: 'parent-a',
            childId: 'child-a',
          );
          for (final screen in [
            const SingleChildScrollView(child: NotificationSettings()),
            const ProgressScreen(),
          ]) {
            await tester.pumpWidget(
              host(
                AppScope(
                  state: app,
                  child: SupportScope(
                    controller: controller,
                    child: Scaffold(body: screen),
                  ),
                ),
                dark: dark,
                locale: Locale(language),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -1600),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
          app.dispose();
        },
      );
    }
  }
}
