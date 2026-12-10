import 'dart:io';

import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/screens/progress/screening_progress_comparison.dart';
import 'package:autism_care_app/screens/screening/ml_result_screen.dart';
import 'package:autism_care_app/services/screening_service.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/services/personalized_activity_routine.dart';
import 'package:autism_care_app/support/services/routine_time_authority.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'build8_ensemble_integration_test.dart' show ensembleResult;
import 'fakes.dart';
import 'personalized_fixture.dart';
import 'phase_five_test.dart' show host;

class _TrustedFixture implements RoutineTimeAuthority {
  DateTime now = DateTime.utc(2026, 1, 1, 12);
  final anchors = <String, RoutineTimeAnchor>{};
  final receipts = <String, Set<int>>{};

  @override
  Future<RoutineTimeAnchor> anchor(
    String owner,
    String key,
    int firstDay, {
    ({String cycleId, String baselineSessionId})? binding,
  }) async => anchors.putIfAbsent(
    key,
    () => RoutineTimeAnchor(now, firstDay, 0, 'UTC'),
  );

  @override
  Future<DateTime> finalize(
    String owner,
    String key,
    int day,
    DateTime civilOpening,
  ) async {
    final anchor = anchors[key]!;
    final saved = receipts.putIfAbsent(key, () => <int>{});
    if (now.isBefore(civilOpening) ||
        (day > anchor.firstDay && !saved.contains(day - 1))) {
      throw RoutineIneligibleFailure(
        day,
        routineDate(civilOpening),
        previousDay: day > anchor.firstDay ? day - 1 : null,
      );
    }
    saved.add(day);
    return now;
  }
}

class _MemoryRoutineStore extends PersonalizedRoutineStore {
  _MemoryRoutineStore(this.cycles);
  final List<PersonalizedRoutine> cycles;

  @override
  Future<List<PersonalizedRoutine>> load(String owner) async =>
      cycles.where((routine) => routine.owner == owner).toList();
}

Future<PersonalizedRoutine> _finishRoutine(
  PersonalizedRoutineStore store,
  _TrustedFixture server,
  String owner,
  PersonalizedRoutine routine,
) async {
  final anchor = server.anchors[routine.timingKey]!;
  for (var day = 1; day <= 15; day++) {
    server.now = anchor.startCivilDate.add(
      Duration(days: day - anchor.firstDay, hours: 12),
    );
    for (final activity in routine.activities(day)) {
      await store.record(
        owner,
        routine.id,
        day,
        activity,
        status: 'Participated',
        comfort: 'Comfortable',
        notes: 'Routine ${routine.id}, Day $day',
        now: server.now,
      );
    }
    routine = await store.finish(owner, routine.id, day, server.now);
  }
  return routine;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('All 40 comparisons apply concern and reverse-scoring semantics', () {
    final originalFlags = <String>{};
    final currentFlags = <String>{};
    for (var i = 0; i < ScreeningQuestions.all.length; i++) {
      final id = ScreeningQuestions.all[i].id;
      switch (i % 4) {
        case 0:
          originalFlags.add(id); // positive change
        case 1:
          originalFlags.add(id);
          currentFlags.add(id); // persistent
        case 2:
          currentFlags.add(id); // new concern
      }
    }
    final original = personalizedFixture(flags: originalFlags, id: 'original');
    final current = personalizedFixture(flags: currentFlags, id: 'assessment');
    final comparison = ScreeningResponseComparison.create(original, current)!;
    expect(comparison.domains, hasLength(4));
    expect(
      comparison.domains.expand((domain) => domain.questions),
      hasLength(40),
    );
    expect(comparison.count(ResponseChangeStatus.improved), 10);
    expect(comparison.count(ResponseChangeStatus.persistent), 10);
    expect(comparison.count(ResponseChangeStatus.newConcern), 10);
    expect(comparison.count(ResponseChangeStatus.unchanged), 10);
    expect(comparison.remainingConcerns, 20);

    for (final question in ScreeningQuestions.all) {
      final before = personalizedFixture(flags: {question.id}, id: 'before');
      final after = personalizedFixture(flags: {}, id: 'after');
      final item = ScreeningResponseComparison.create(before, after)!.domains
          .expand((domain) => domain.questions)
          .firstWhere((value) => value.question.number == question.number);
      expect(item.status, ResponseChangeStatus.improved, reason: question.id);
      expect(item.previous, question.riskResponse, reason: question.id);
      expect(item.current, !question.riskResponse, reason: question.id);
    }
  });

  test(
    'Zero, partial, no-remaining and missing-history cases stay explicit',
    () {
      final original = personalizedFixture(
        id: 'original',
        flags: {'social_01', 'speech_04'},
      );
      final unchanged = personalizedFixture(
        id: 'unchanged',
        flags: {'social_01', 'speech_04'},
      );
      final zero = ScreeningResponseComparison.create(original, unchanged)!;
      expect(zero.count(ResponseChangeStatus.improved), 0);
      expect(zero.count(ResponseChangeStatus.persistent), 2);

      final mixed = ScreeningResponseComparison.create(
        original,
        personalizedFixture(id: 'mixed', flags: {'speech_04', 'motor_01'}),
      )!;
      expect(mixed.count(ResponseChangeStatus.improved), 1);
      expect(mixed.count(ResponseChangeStatus.persistent), 1);
      expect(mixed.count(ResponseChangeStatus.newConcern), 1);

      final clear = ScreeningResponseComparison.create(
        original,
        personalizedFixture(id: 'clear', flags: {}),
      )!;
      expect(clear.remainingConcerns, 0);
      expect(
        ScreeningResponseComparison.create(
          original,
          personalizedFixture(
            id: 'partial',
          ).copyWith(answers: personalizedFixture().answers.take(39).toList()),
        ),
        isNull,
      );
    },
  );

  test(
    'Four trusted routines and assessments persist without duplicates',
    () async {
      final directory = await Directory.systemTemp.createTemp('build19-cycle-');
      addTearDown(() => directory.delete(recursive: true));
      final server = _TrustedFixture();
      final routines = PersonalizedRoutineStore(
        directory: () async => directory,
        timeAuthority: server,
      );
      const owner = 'parent-a/child-a';
      final backend = FakeFirestoreService();
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: backend,
        screeningService: ScreeningService(allowDevelopmentScoring: true),
        personalizedRoutines: routines,
      );
      var baseline = personalizedFixture(
        parent: 'parent-a',
        child: 'child-a',
        id: 'initial',
        flags: {'motor_02'},
      );
      final sessions = <ScreeningSession>[baseline];
      final ids = <String>{};
      for (var cycle = 1; cycle <= 4; cycle++) {
        server.now = DateTime.utc(2026, cycle, 1, 12);
        var routine = await routines.start(
          owner,
          baseline,
          await ClientActivityCatalog.load(),
          server.now,
        );
        expect(ids.add(routine.id), isTrue);
        routine = await _finishRoutine(routines, server, owner, routine);
        expect(routine.complete, isTrue);
        baseline = personalizedFixture(
          parent: 'parent-a',
          child: 'child-a',
          id: routine.assessmentSessionId,
          flags: {'motor_02'},
          completed: server.now,
        ).copyWith(classifierVersion: EnsembleModels.sessionMethod);
        sessions.add(baseline);
        await backend.saveMLResult(ensembleResult(baseline));
        expect(
          await state.countCycleAssessments(
            'parent-a',
            'child-a',
            sessions,
            routineStore: routines,
          ),
          cycle,
        );
      }
      expect((await routines.load(owner)), hasLength(4));
      await expectLater(
        routines.start(
          owner,
          baseline,
          await ClientActivityCatalog.load(),
          server.now,
        ),
        throwsStateError,
      );
      expect((await routines.load(owner)), hasLength(4));
      expect(
        await state.countCycleAssessments(
          'parent-a',
          'child-b',
          sessions,
          routineStore: routines,
        ),
        0,
      );
      state.dispose();
    },
  );

  testWidgets('Assessment View Progress opens persisted comparison', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('build19-nav-'),
    ))!;
    addTearDown(() => directory.delete(recursive: true));
    final routines = PersonalizedRoutineStore(directory: () async => directory);
    const owner = 'parent-a/child-a';
    final initial = personalizedFixture(
      parent: 'parent-a',
      child: 'child-a',
      id: 'initial',
      flags: {'motor_02', 'social_01'},
    );
    final routine = (await tester.runAsync(() async {
      var value = await routines.start(
        owner,
        initial,
        await ClientActivityCatalog.load(),
        DateTime(2026, 1, 1),
      );
      for (var day = 1; day <= 15; day++) {
        for (final activity in value.activities(day)) {
          await routines.record(
            owner,
            value.id,
            day,
            activity,
            status: 'Participated',
            comfort: 'Comfortable',
            notes: '',
            now: DateTime(2026, 1, day),
          );
        }
        value = await routines.finish(
          owner,
          value.id,
          day,
          DateTime(2026, 1, day),
        );
      }
      return value;
    }))!;
    final memoryRoutines = _MemoryRoutineStore([routine]);
    final assessment = personalizedFixture(
      parent: 'parent-a',
      child: 'child-a',
      id: routine.assessmentSessionId,
      flags: {'motor_02', 'cognitive_01'},
      completed: DateTime.utc(2026, 1, 16, 12),
    ).copyWith(classifierVersion: EnsembleModels.sessionMethod);
    final backend = FakeFirestoreService()
      ..children[owner] = testChild()
      ..sessions[initial.sessionId] = initial
      ..sessions[assessment.sessionId] = assessment;
    await backend.saveMLResult(ensembleResult(initial));
    await backend.saveMLResult(ensembleResult(assessment));
    final state = AppState(
      authService: FakeAuthService(current: parent),
      store: backend,
      screeningService: ScreeningService(allowDevelopmentScoring: true),
      personalizedRoutines: memoryRoutines,
    )..start();
    await flush();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: host(MLResultScreen(session: assessment, childName: 'Child A')),
      ),
    );
    final button = find.text('View Progress');
    for (var i = 0; i < 100 && button.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(button, findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    final title = find.text('Screening progress comparison');
    for (var i = 0; i < 100 && title.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(title, findsOneWidget);
    expect(
      find.text('Original screening vs latest assessment scores'),
      findsOneWidget,
    );
    expect(find.textContaining('Completed assessments: 1'), findsOneWidget);
    expect(find.text('Milestones'), findsNothing);
    expect(find.textContaining(' -> Latest score'), findsNWidgets(4));
    expect(find.textContaining(' | Current:'), findsNWidgets(40));
    expect(find.textContaining(' - 15 days finalized'), findsOneWidget);
    expect(find.textContaining('Q1:'), findsOneWidget);
    expect(find.textContaining('Q40:'), findsOneWidget);
    final comparisonText = tester
        .widgetList<AppText>(find.byType(AppText))
        .map((widget) => widget.data)
        .join('\n');
    expect(comparisonText, isNot(contains(RegExp(r'â|Ã|€|ç'))));

    const printing = MethodChannel('net.nfet.printing');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final shares = <MethodCall>[];
    messenger.setMockMethodCallHandler(printing, (call) async {
      shares.add(call);
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(printing, null));
    final export = find.text('Download Progress Report (PDF)');
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pumpAndSettle();
    expect(shares, hasLength(1));
    expect(shares.single.method, 'sharePdf');
    final payload = shares.single.arguments as Map;
    expect(payload['name'], 'AutiSense_Progress_Comparison.pdf');
    final bytes = payload['doc'] as Uint8List;
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    const samplePath = String.fromEnvironment('AUTISENSE_QA_COMPARISON_PDF');
    if (samplePath.isNotEmpty) {
      await tester.runAsync(() => File(samplePath).writeAsBytes(bytes));
    }

    await state.addChild(testChild(id: 'child-b'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pumpAndSettle();
    expect(
      shares,
      hasLength(1),
      reason: 'Different selected child cannot export',
    );
    state.selectChild('child-a');

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: host(
          ScreeningProgressComparisonScreen(assessment: assessment),
          dark: true,
          locale: const Locale('ur'),
        ),
      ),
    );
    for (var i = 0; i < 100 && title.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(Theme.of(tester.element(title)).brightness, Brightness.dark);
    expect(
      Directionality.of(
        tester.element(find.byType(ScreeningProgressComparisonScreen)),
      ),
      TextDirection.rtl,
    );
    expect(find.textContaining(' | Current:'), findsNWidgets(40));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
