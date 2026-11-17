import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:autism_care_app/support/models/activity_guidance.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';

import '../test/phase_five_test.dart' show host;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<List<Map<String, dynamic>>> catalog() async =>
      (jsonDecode(
                await rootBundle.loadString('assets/exercises/catalog.json'),
              )['activities']
              as List)
          .cast<Map<String, dynamic>>();
  Future<void> ready(WidgetTester tester, Map<String, dynamic> row) async {
    for (var i = 0; i < 100; i++) {
      final restoring = find
          .byKey(const ValueKey('restoring-participation'))
          .evaluate()
          .isNotEmpty;
      final videoWaiting =
          row['videoAsset'] != null && find.text('Play').evaluate().isEmpty;
      if (!restoring && !videoWaiting) return;
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets(
    'All 40 actual Android exercise detail screens preserve questions and formatted content',
    (tester) async {
      final rows = await catalog();
      expect(rows.length, 40);
      for (final row in rows) {
        await tester.pumpWidget(
          host(
            ClientActivityDetail(
              key: ValueKey(row['id']),
              item: row,
              owner: 'formatting-ui-qa/child-a',
            ),
          ),
        );
        await tester.pump();
        await ready(tester, row);
        final g = ActivityGuidance.fromActivity(row);
        expect(
          find.text(
            g.sections.singleWhere((s) => s.heading == 'Question').lines.single,
          ),
          findsOneWidget,
          reason: row['id'],
        );
        expect(find.textContaining('Concern response'), findsNothing);
        expect(find.textContaining('risk point'), findsNothing);
        expect(
          tester.widget<Text>(find.text(g.questionTitle)).style!.fontWeight,
          FontWeight.bold,
        );
        for (final section in g.sections) {
          expect(
            tester
                .widget<Text>(find.text('${section.heading}:'))
                .style!
                .fontWeight,
            FontWeight.bold,
          );
        }
        if (row['videoAsset'] != null) {
          expect(find.text('Play'), findsOneWidget, reason: row['id']);
        }
        expect(tester.takeException(), isNull, reason: row['id']);
        debugPrint('Verified Android formatting: ${row['id']}');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    },
  );
  for (final id in ['motor-q2', 'speech-q9']) {
    testWidgets('Android screenshot and complete precautions: $id', (
      tester,
    ) async {
      final row = (await catalog()).singleWhere((r) => r['id'] == id);
      await tester.pumpWidget(
        host(
          ClientActivityDetail(item: row, owner: 'formatting-ui-qa/child-a'),
        ),
      );
      await tester.pump();
      await ready(tester, row);
      await tester.pumpAndSettle();
      final output = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/formatting-qa',
      );
      await output.create(recursive: true);
      // Conversion is confined to this screenshot-only test. SDK teardown restores
      // the Android surface before later tests create video textures.
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
      await File('${output.path}/$id-top.png')
          .writeAsBytes(await binding.takeScreenshot('$id-top'));
      await tester.ensureVisible(find.text('Precautions:'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Concern response'), findsNothing);
      expect(tester.takeException(), isNull);
      await File('${output.path}/$id-precautions.png')
          .writeAsBytes(await binding.takeScreenshot('$id-precautions'));
    });
  }
}
