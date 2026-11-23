import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/support/widgets/support_scope.dart';
import 'package:autism_care_app/support/widgets/offline_activity_entry.dart';
import 'package:autism_care_app/support/screens/exercise_screen.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';

import 'phase_four_test.dart' show MemorySupportRepository;
import 'phase_five_test.dart' show host;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source = jsonDecode(
    File('assets/exercises/catalog.json').readAsStringSync(),
  );
  final rows = ClientActivityCatalog.parse(source);
  test('One installed catalog covers all domains and 18 media files', () async {
    final installed = await ClientActivityCatalog.load();
    expect(installed.length, 40);
    expect(
      installed.map((r) => r['videoAsset']).whereType<String>().toSet().length,
      18,
    );
    expect(
      installed
          .where((r) => r['domain'] == 'motor' && r['videoAsset'] == null)
          .length,
      10,
    );
  });
  test('Invalid/missing entries and remote media fail closed', () {
    expect(
      () => ClientActivityCatalog.parse({'activities': rows.take(39).toList()}),
      throwsFormatException,
    );
    expect(
      () => ClientActivityCatalog.parse({
        'activities': [rows[1], ...rows.skip(1)],
      }),
      throwsFormatException,
    );
    expect(
      () => ClientActivityCatalog.parse({
        'activities': [
          {...rows[0], 'videoAsset': 'https://invalid.example/video.mp4'},
          ...rows.skip(1),
        ],
      }),
      throwsFormatException,
    );
  });
  testWidgets(
    'Missing reviewed schedule preserves library and parent-selected planner',
    (tester) async {
      final controller = SupportController(
        repository: MemorySupportRepository(),
        parentId: 'p',
        childId: 'c',
      );
      await controller.load();
      await controller.action(
        () async => throw StateError('Exercise content is not installed.'),
      );
      expect(controller.error, 'Exercise content is not installed.');
      await tester.pumpWidget(
        host(
          SupportScope(controller: controller, child: const ExerciseScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Activity library'), findsOneWidget);
      expect(find.text('Exercise content is not installed.'), findsNothing);
      expect(find.text('Start 15-day cycle'), findsOneWidget);
      expect(
        find.textContaining('reviewed day-by-day schedule'),
        findsNothing,
      );
      expect(controller.data.cycles, isEmpty);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
  testWidgets(
    'Saved-program network failure leaves bundled activities available',
    (tester) async {
      final repository = MemorySupportRepository()
        ..failure = StateError('offline');
      final controller = SupportController(
        repository: repository,
        parentId: 'p',
        childId: 'new-child',
      );
      await controller.load();
      await tester.pumpWidget(
        host(
          SupportScope(controller: controller, child: const ExerciseScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Activity library'), findsOneWidget);
      expect(find.textContaining('You can still browse'), findsOneWidget);
      expect(find.text('Start 15-day cycle'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
  testWidgets('Daily local-content Retry reloads its failed catalog', (
    tester,
  ) async {
    var calls = 0;
    Future<List<Map<String, dynamic>>> load() async {
      if (++calls == 1) throw const FormatException('missing catalog');
      return rows;
    }

    await tester.pumpWidget(host(OfflineActivityEntry(catalogLoader: load)));
    await tester.pumpAndSettle();
    expect(find.text('Activity library'), findsNothing);
    await tester.tap(find.text('Retry activities'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Activity library'), findsOneWidget);
  });
  testWidgets(
    'Library Retry reloads failed local data without a network dependency',
    (tester) async {
      var calls = 0;
      Future<List<Map<String, dynamic>>> load() async {
        if (++calls == 1) throw const FormatException('invalid catalog');
        return rows;
      }

      await tester.pumpWidget(host(ClientActivityLibrary(catalogLoader: load)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text(rows.first['title']), findsOneWidget);
    },
  );
}
