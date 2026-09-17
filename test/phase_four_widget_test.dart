import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:autism_care_app/support/services/referral_service.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/support/widgets/support_scope.dart';
import 'package:autism_care_app/support/screens/exercise_screen.dart';
import 'package:autism_care_app/support/screens/assessment_screen.dart';
import 'package:autism_care_app/screens/referral/referral_screen.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';

import 'phase_four_test.dart' show MemorySupportRepository, cycleFixture;

class DeniedLocation implements ReferralLocationService {
  int calls = 0;
  @override
  Future<Position> locate() async {
    calls++;
    throw StateError(
      'Location permission was not granted. Enter a city or area instead.',
    );
  }
}

class EmptyPlaces implements PlacesService {
  int calls = 0;
  String? lastArea;
  @override
  bool get configured => true;
  @override
  Future<List<Specialist>> search(
    String area,
    String specialty,
    double radius,
    double minimumRating, {
    Position? location,
  }) async {
    calls++;
    lastArea = area;
    return [];
  }
}

void main() {
  zones.initializeTimeZones();
  testWidgets(
    'Referral does not request location on build; denial preserves manual search',
    (tester) async {
      final location = DeniedLocation(), places = EmptyPlaces();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReferralScreen(location: location, places: places),
          ),
        ),
      );
      expect(location.calls, 0);
      await tester.tap(find.text('Use current location'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Location permission was not granted'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'Chicago');
      await tester.ensureVisible(find.text('Find nearby options'));
      await tester.tap(find.text('Find nearby options'));
      await tester.pumpAndSettle();
      expect(places.lastArea, 'Chicago');
      expect(places.calls, 1);
    },
  );
  testWidgets(
    'Missing Maps/Places configuration has an external search fallback',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ReferralScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('In-app map search unavailable'), findsOneWidget);
      expect(find.text('Search in external Google Maps'), findsOneWidget);
    },
  );
  testWidgets(
    'Cycle day cards complete and locked future days cannot be changed',
    (tester) async {
      final cycle = cycleFixture(
        start: DateTime.now().toUtc().toIso8601String().split('T').first,
        zone: 'UTC',
      );
      final repo = MemorySupportRepository()
        ..snapshot = SupportSnapshot(cycles: [cycle]);
      final c = SupportController(
        repository: repo,
        parentId: 'p',
        childId: 'c',
      );
      await c.load();
      await tester.pumpWidget(
        MaterialApp(
          home: SupportScope(controller: c, child: const ExerciseScreen()),
        ),
      );
      await tester.ensureVisible(find.byType(CheckboxListTile).first);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      expect(repo.writes, 1);
      expect(c.data.totalExercises, 1);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, '3'));
      await tester.tap(find.widgetWithText(ChoiceChip, '3'));
      await tester.pumpAndSettle();
      expect(find.text('Complete previous day first'), findsOneWidget);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .onChanged,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
  testWidgets(
    'Reflection result displays score, pending policy, and clinical disclaimer',
    (tester) async {
      final repo = MemorySupportRepository(),
          c = SupportController(
            repository: MemorySupportRepository(),
            parentId: 'p',
            childId: 'c',
          );
      final a = BehavioralAssessment(
        cycleId: 'cycle-1',
        answers: List.filled(10, 2),
        createdAt: DateTime.now(),
      );
      repo.snapshot = SupportSnapshot(
        cycles: [cycleFixture()],
        assessments: [a],
      );
      c.data = repo.snapshot;
      await tester.pumpWidget(
        MaterialApp(
          home: SupportScope(
            controller: c,
            child: AssessmentScreen(cycle: cycleFixture(), existing: a),
          ),
        ),
      );
      expect(find.text('Score: 20 / 30'), findsOneWidget);
      expect(
        find.text('Pending review'),
        findsOneWidget,
      );
      expect(find.text(AppStrings.disclaimer), findsOneWidget);
      expect(
        find.textContaining('Your score is saved without an outcome label'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
  testWidgets('No child produces a safe exercise navigation state', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ExerciseScreen()));
    expect(find.text('Select a child on Home first.'), findsOneWidget);
  });
}
