// Explicit Android network QA, excluded from the normal offline Flutter suite.
// Does not initialize Firebase, sign out, or touch persisted account data.
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/screens/referral/referral_screen.dart';
import 'package:autism_care_app/support/services/demo_places_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('AUTISENSE_RUN_MAPS_NETWORK_QA');

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(finder, findsOneWidget);
  }

  Widget harness(ReferralMapsConfig config) => MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: SafeArea(child: ReferralScreen(config: config)),
    ),
  );

  testWidgets('Android missing key keeps manual search available', (
    tester,
  ) async {
    await tester.pumpWidget(harness(const ReferralMapsConfig(demoKey: '')));
    await tester.pumpAndSettle();
    expect(find.text('In-app map search unavailable'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Lahore');
    await tester.pumpAndSettle();
    expect(find.text('Search in external Google Maps'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    expect(find.text('Directions'), findsNothing);
  }, skip: !enabled);

  testWidgets('Android invalid key fails safely in real WebView and Places', (
    tester,
  ) async {
    // Deliberately invalid noncredential, never a real API key.
    await tester.pumpWidget(
      harness(const ReferralMapsConfig(demoKey: 'invalid-qa-placeholder')),
    );
    await tester.pump();
    expect(find.text('Close map'), findsNothing);
    await tester.ensureVisible(find.text('View Interactive Map'));
    await tester.tap(find.text('View Interactive Map'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Lahore');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.ensureVisible(find.text('Find nearby options'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Find nearby options'));
    await waitFor(tester, find.text('Search unavailable'));
    await waitFor(tester, find.text('Try Again'));
    expect(find.text('Search in external Google Maps'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    expect(find.text('Directions'), findsNothing);
    // The city remains editable after both services fail.
    await tester.enterText(find.byType(TextField), 'Karachi');
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Karachi',
    );
  }, skip: !enabled);
}
