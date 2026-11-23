import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/support/screens/parent_activity_planner_screen.dart';
import 'package:autism_care_app/support/services/parent_activity_planner.dart';

import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Build11 archived routines remain read-only', (t) async {
    await t.pumpWidget(
      host(
        ParentActivityPlannerScreen(
          owner: 'legacy-qa/child',
          plan: ParentActivityPlan(
            id: 'legacy',
            choices: {
              1: ['motor-q2'],
            },
          ),
          store: ParentActivityPlanner(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('motor-q2'), findsOneWidget);
    expect(find.text('Choose or change activities'), findsNothing);
    expect(find.text('Finish day and continue'), findsNothing);
  });
}
