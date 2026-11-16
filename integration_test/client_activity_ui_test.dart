import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';

import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Motor participation saves, reopens and stays isolated by child',
    (tester) async {
      final data = jsonDecode(
        await rootBundle.loadString('assets/exercises/catalog.json'),
      );
      final item = (data['activities'] as List).firstWhere(
        (a) => a['id'] == 'motor-q1',
      ) as Map<String, dynamic>;
      Future<void> open(String owner) async {
        await tester.pumpWidget(
          host(
            ClientActivityDetail(key: UniqueKey(), item: item, owner: owner),
          ),
        );
        await tester.pumpAndSettle();
        for (
          var i = 0;
          i < 100 &&
              find
                  .byKey(const ValueKey('restoring-participation'))
                  .evaluate()
                  .isNotEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await open('isolated-native-qa/child-a');
      await tester.ensureVisible(find.text('Participated'));
      await tester.tap(find.text('Participated'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Comfortable'));
      await tester.tap(find.text('Comfortable'));
      await tester.enterText(find.byType(TextField), 'QA participation note');
      await tester.ensureVisible(find.text('Save participation'));
      await tester.tap(find.text('Save participation'));
      await tester.pumpAndSettle();
      await open('isolated-native-qa/child-a');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'QA participation note',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Participated'))
            .selected,
        true,
      );
      await open('isolated-native-qa/child-b');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.byType(AspectRatio), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Real video UI play pause fullscreen exit and disposal', (
    tester,
  ) async {
    final data = jsonDecode(
      await rootBundle.loadString('assets/exercises/catalog.json'),
    );
    final item = (data['activities'] as List).firstWhere(
      (a) => a['id'] == 'social-q1',
    ) as Map<String, dynamic>;
    await tester.pumpWidget(
      host(
        ClientActivityDetail(item: item, owner: 'isolated-native-qa/child-a'),
      ),
    );
    for (var i = 0; i < 100 && find.text('Play').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Play'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pump();
    await tester.tap(find.text('Fullscreen'));
    await tester.pumpAndSettle();
    expect(find.text('Video'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
