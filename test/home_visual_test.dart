import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/app.dart';
import 'package:autism_care_app/core/constants/app_strings.dart';
import 'package:autism_care_app/widgets/navigation/app_bottom_nav.dart';

import 'fakes.dart';

void main() {
  for (final width in [360.0, 390.0, 430.0]) {
    for (final accessible in [false, true]) {
      testWidgets('Home $width dark RTL large text=$accessible', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = accessible
            ? 1.6
            : 1;
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: accessible);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final state = await signedInState();
        await state.addChild(testChild());
        await flush();
        state.setThemeMode(accessible ? ThemeMode.dark : ThemeMode.light);
        state.setLanguage(accessible ? AppLanguage.urdu : AppLanguage.english);
        await tester.pumpWidget(AutismCareApp(state: state));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('AutiSense'), findsOneWidget);
        expect(find.byType(CareNavItem), findsNWidgets(5));
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -650),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -650),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        state.dispose();
      });
    }
  }
}
