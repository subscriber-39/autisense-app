import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/screens/screening/screening_screen.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/widgets/info_card.dart';
import 'package:autism_care_app/data/screening_questions.dart';

import 'fakes.dart';
import 'phase_five_test.dart' show host;
import 'client_reconciliation_test.dart' show rubricFixture;

void main() {
  for (final width in [360.0, 390.0, 430.0]) {
    for (final large in [false, true]) {
      for (final urdu in [false, true]) {
        testWidgets('Compact screening notice $width large=$large RTL=$urdu', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 850);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = large ? 2 : 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final store = FakeFirestoreService()
            ..children['parent-a/child-a'] = testChild()
            ..sessions['fixture'] = rubricFixture([8, 3, 6, 0]);
          final app = await signedInState(store: store);
          await tester.pumpWidget(
            host(
              AppScope(state: app, child: const ScreeningScreen()),
              dark: large,
              locale: Locale(urdu ? 'ur' : 'en'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Project screening rubric'), findsNothing);
          expect(
            find.textContaining('questionnaire AI analysis is unavailable'),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('screening-about-notice')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          if (!large && !urdu) {
            expect(find.text('About this screening'), findsNothing);
            final height = tester
                .getSize(find.byKey(const ValueKey('screening-about-notice')))
                .height;
            await tester.pumpWidget(
              host(
                const SingleChildScrollView(
                  padding: EdgeInsets.all(20),
                  child: InfoCard(
                    title: 'Project screening rubric',
                    message:
                        '${ScreeningQuestions.notice}\nYour answers can be saved even when questionnaire AI analysis is unavailable.',
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final oldHeight = tester.getSize(find.byType(InfoCard)).height;
            expect(height, lessThan(oldHeight * .8));
          }
          await tester.pumpWidget(const SizedBox());
          app.dispose();
        });
      }
    }
  }
}
