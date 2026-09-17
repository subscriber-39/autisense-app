import 'package:autism_care_app/widgets/navigation/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:autism_care_app/app.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/models/support_models.dart';

import '../test/fakes.dart';
import '../test/phase_four_test.dart'
    show MemorySupportRepository, cycleFixture;

/// This device test uses memory stores exclusively. It never calls Firebase or
/// writes synthetic health/activity records into the configured live project.
class DeviceSupportRepository extends MemorySupportRepository {
  @override
  Future<SupportSnapshot> load(String p, String c) async => snapshot;
  @override
  Future<void> assess(InterventionCycle c, BehavioralAssessment a) async {
    if (snapshot.assessments.any((v) => v.cycleId == a.cycleId)) return;
    snapshot = SupportSnapshot(
      cycles: snapshot.cycles,
      days: snapshot.days,
      assessments: [...snapshot.assessments, a],
      preferences: snapshot.preferences,
    );
  }

  @override
  Future<void> preferences(
    String p,
    String c,
    NotificationPreferences n,
  ) async {
    snapshot = SupportSnapshot(
      cycles: snapshot.cycles,
      days: snapshot.days,
      assessments: snapshot.assessments,
      preferences: n,
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  zones.initializeTimeZones();
  testWidgets(
    'On-device 15-day demo cycle, baseline, completions, reflection and progress',
    (tester) async {
      expect(
        const bool.fromEnvironment('ALLOW_DEVELOPMENT_CONTENT'),
        true,
        reason:
            'Run this isolated device test with the explicit development flag.',
      );
      final store = FakeFirestoreService()
        ..children['parent-a/child-a'] = testChild();
      final source = cycleFixture(
        start: DateTime.now().toUtc().toIso8601String().split('T').first,
        zone: 'UTC',
      );
      final cycle = InterventionCycle(
        cycleId: 'cycle-1',
        parentId: parent.uid,
        childId: 'child-a',
        startDate: source.startDate,
        zoneId: 'UTC',
        createdAt: DateTime.now(),
        schedule: source.schedule,
      );
      final repo = DeviceSupportRepository()
        ..snapshot = SupportSnapshot(cycles: [cycle]);
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: store,
        supportRepository: repo,
      );
      await tester.pumpWidget(AutismCareApp(state: state));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      Future<void> tapText(String text) async {
        final target = find.text(text).first;
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tapText('Daily Exercises');
      await tapText('Optional baseline reflection');
      for (var i = 0; i < 10; i++) {
        final target = find.widgetWithText(ChoiceChip, 'Sometimes').at(i);
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      await tapText('Save reflection');
      expect(find.text('Score: 10 / 30'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (var day = 1; day <= 15; day++) {
        final dayChip = find.widgetWithText(ChoiceChip, '$day');
        await tester.ensureVisible(dayChip);
        await tester.tap(dayChip);
        await tester.pumpAndSettle();
        for (var item = 0; item < 4; item++) {
          final target = find.byType(CheckboxListTile).at(item);
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }
      }
      expect(repo.snapshot.totalExercises, 60);
      await tapText('Post-cycle reflection');
      for (var i = 0; i < 10; i++) {
        final target = find.widgetWithText(ChoiceChip, 'Often').at(i);
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      await tapText('Save reflection');
      expect(find.text('Score: 20 / 30'), findsOneWidget);
      expect(
        find.textContaining('Development assumption only: Improved'),
        findsOneWidget,
      );
      expect(
        repo.snapshot.cycles.length,
        1,
        reason: 'No automatic cycle progression',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CareNavItem, 'Progress'));
      await tester.pumpAndSettle();
      expect(find.text('Activities completed'), findsOneWidget);
      expect(find.text('60'), findsWidgets);
      expect(find.text('Assessment score over time'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
      await tester.pumpAndSettle();
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
