import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/support/state/support_controller.dart';
import 'package:autism_care_app/support/widgets/support_scope.dart';
import 'package:autism_care_app/support/screens/exercise_screen.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';
import 'package:autism_care_app/support/services/client_activity_catalog.dart';

import '../test/fakes.dart';
import '../test/phase_four_test.dart' show MemorySupportRepository;
import '../test/phase_five_test.dart' show host;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final newlyRegistered in [false, true]) {
    testWidgets(
      'Daily offline library with ${newlyRegistered ? 'new' : 'existing'} child and missing schedule',
      (tester) async {
        final store = FakeFirestoreService()..children['child-a'] = testChild();
        final app = await signedInState(store: store);
        final child = newlyRegistered ? 'exercise-fix-new-child' : 'child-a';
        if (newlyRegistered) {
          await app.addChild(testChild(id: child));
          await flush();
        }
        app.selectChild(child);
        final repo = MemorySupportRepository()
          ..failure = StateError('offline saved-program service');
        final controller = SupportController(
          repository: repo,
          parentId: 'parent-a',
          childId: child,
        );
        await controller.load();
        await tester.pumpWidget(
          AppScope(
            state: app,
            child: host(
              SupportScope(
                controller: controller,
                child: const ExerciseScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Start 15-day cycle'), findsOneWidget);
        expect(find.text('Exercise content is not installed.'), findsNothing);
        expect(
          find.textContaining('reviewed day-by-day schedule'),
          findsNothing,
        );
        expect((await ClientActivityCatalog.load()).length, 40);
        await tester.tap(find.text('Activity library'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Social Q1 activity'));
        await tester.pump();
        for (var i = 0; i < 100 && find.text('Play').evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(find.byType(ClientActivityDetail), findsOneWidget);
        expect(find.text('Play'), findsOneWidget);
        await tester.ensureVisible(find.text('Play'));
        await tester.tap(find.text('Play'));
        await tester.pump(const Duration(milliseconds: 750));
        expect(find.text('Pause'), findsOneWidget);
        await tester.tap(find.text('Pause'));
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Activity library'), findsOneWidget);
        expect(find.text('Start 15-day cycle'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        app.dispose();
      },
    );
  }
}
