import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/screens/screening/screening_screen.dart';
import 'package:autism_care_app/models/screening_session.dart';

import 'fakes.dart';
import 'phase_five_test.dart' show host;
import 'client_reconciliation_test.dart' show rubricFixture;

void main() {
  for (final mode in [
    'empty',
    'incomplete',
    'normal',
    'severe',
    'historical',
  ]) {
    testWidgets(
      'Landing $mode preserves actions and shows only supported results',
      (tester) async {
        final store = FakeFirestoreService()
          ..children['parent-a/child-a'] = testChild();
        if (mode != 'empty') {
          var session = rubricFixture(
            mode == 'severe' ? [8, 3, 6, 0] : [0, 3, 6, 0],
          );
          if (mode == 'incomplete') {
            session = session.copyWith(isComplete: false);
          }
          if (mode == 'historical') {
            session = ScreeningSession.fromMap({
              ...session.toMap(),
              'questionnaireVersion': 'development-v1',
            });
          }
          store.sessions['fixture'] = session;
        }
        final app = await signedInState(store: store);
        int? destination;
        await tester.pumpWidget(
          host(
            AppScope(
              state: app,
              child: ScreeningScreen(onNavigate: (v) => destination = v),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = mode == 'empty'
            ? 'Start Screening'
            : mode == 'incomplete'
            ? 'Continue Screening'
            : 'Start New Screening';
        expect(find.text(label), findsOneWidget);
        expect(find.text('About this screening'), findsNothing);
        expect(find.textContaining('confidence'), findsNothing);
        if (mode == 'severe' || mode == 'normal') {
          for (final domain in ['Social', 'Speech', 'Cognitive', 'Motor']) {
            expect(find.text(domain), findsOneWidget);
          }
          expect(find.text('Mild'), findsOneWidget);
          expect(find.text('Moderate'), findsOneWidget);
          expect(
            find.text('Referral recommended'),
            mode == 'severe' ? findsOneWidget : findsNothing,
          );
          if (mode == 'severe') {
            await tester.ensureVisible(find.text('View Referral Options'));
            await tester.tap(find.text('View Referral Options'));
            expect(destination, 3);
          }
          await tester.ensureVisible(find.text('View Full Result'));
          await tester.tap(find.text('View Full Result'));
          await tester.pumpAndSettle();
          expect(find.text('Screening results'), findsWidgets);
        }
        if (mode == 'historical') {
          expect(find.text('Social'), findsNothing);
          expect(find.text('View Full Result'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      },
    );
  }
}
