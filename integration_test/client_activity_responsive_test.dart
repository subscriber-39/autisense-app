import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';

import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in ['360', '390', 'large', 'dark', 'urdu', 'landscape']) {
    testWidgets('Activity responsive and keyboard: $mode', (tester) async {
      final data = jsonDecode(
        await rootBundle.loadString('assets/exercises/catalog.json'),
      );
      final item = (data['activities'] as List).firstWhere(
        (a) => a['id'] == 'motor-q5',
      ) as Map<String, dynamic>;
      final size = mode == 'landscape'
          ? const Size(800, 360)
          : Size(mode == '390' ? 390 : 360, 800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        host(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(mode == 'large' ? 2 : 1),
            ),
            child: ClientActivityDetail(
              item: item,
              owner: 'responsive-qa/$mode',
            ),
          ),
          dark: mode == 'dark',
          locale: Locale(mode == 'urdu' ? 'ur' : 'en'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byType(TextField),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(TextField), 'Keyboard layout QA');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}
