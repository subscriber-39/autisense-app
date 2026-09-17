// Isolated native UI fixtures. Never initialize Firebase or install this target
// as a client artifact. Enabled only by AUTISENSE_RUN_PROFILE_QA=true.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/screens/home/home_screen.dart';
import 'package:autism_care_app/screens/child_registration/child_registration_screen.dart';
import 'package:autism_care_app/screens/settings/settings_screen.dart';
import 'package:autism_care_app/screens/screening/screening_screen.dart';
import 'package:autism_care_app/screens/screening/project_rubric_screen.dart';
import 'package:autism_care_app/widgets/app_text_field.dart';
import 'package:autism_care_app/widgets/child_avatar.dart';

import '../test/fakes.dart';
import '../test/phase_five_test.dart' show host;
import '../test/client_reconciliation_test.dart' show rubricFixture;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('AUTISENSE_RUN_PROFILE_QA');
  for (final mode in ['normal', 'dark', 'large', 'urdu']) {
    testWidgets(
      'Native Build5 registration, avatars, results and settings: $mode',
      (tester) async {
        var converted = false;
        final temp = await getTemporaryDirectory();
        final photoDir = Directory('${temp.path}/build5_fixture_photos');
        final evidence = Directory('${temp.path}/build5_evidence');
        await evidence.create(recursive: true);
        final store = FakeFirestoreService()
          ..sessions['fixture'] = rubricFixture([8, 3, 6, 0]);
        final app = AppState(
          authService: FakeAuthService(current: parent),
          store: store,
          photoDirectory: () async => photoDir,
        );
        app.start();
        await flush();
        await app.addChild(testChild());
        await app.addChild(testChild(id: 'child-b'));
        await flush();
        final first = (await rootBundle.load(
          'assets/branding/autisense_mark.png',
        )).buffer.asUint8List();
        final second = (await rootBundle.load(
          'assets/branding/autisense_icon.png',
        )).buffer.asUint8List();
        await app.photos.save('parent-a', 'child-a', first);
        await app.photos.save('parent-a', 'child-b', second);
        app.selectChild('child-a');
        await flush();
        Future<void> show(Widget screen) async {
          await tester.pumpWidget(
            host(
              AppScope(
                state: app,
                child: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(mode == 'large' ? 1.8 : 1),
                    ),
                    child: Scaffold(body: SafeArea(child: screen)),
                  ),
                ),
              ),
              dark: mode == 'dark' || mode == 'urdu',
              locale: Locale(mode == 'urdu' ? 'ur' : 'en'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        Future<void> capture(String name) async {
          if (!converted) {
            await binding.convertFlutterSurfaceToImage();
            converted = true;
            await tester.pump();
          }
          final bytes = await binding.takeScreenshot('build5-$mode-$name');
          await File('${evidence.path}/$mode-$name.png').writeAsBytes(bytes);
        }

        await show(HomeScreen(onNavigate: (_) {}));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        await capture('home-a');
        app.selectChild('child-b');
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 1));
        await capture('home-b');
        expect(find.byType(ChildAvatar), findsOneWidget);
        app.selectChild('child-a');
        await flush();
        await show(const ChildRegistrationScreen());
        final field = find.byWidgetPredicate(
          (w) => w is AppTextField && w.label == 'Date of Birth',
        );
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        final ok = MaterialLocalizations.of(
          tester.element(find.byType(DatePickerDialog)),
        ).okButtonLabel;
        await tester.tap(find.text(ok));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AppTextField>(field).controller.text,
          contains('${DateTime.now().year - 3}'),
        );
        await capture('registration');
        await show(const ScreeningScreen());
        await capture('landing');
        await show(
          ProjectRubricScreen(
            session: rubricFixture([8, 3, 6, 0]),
            childName: 'QA fixture',
          ),
        );
        await capture('result');
        await show(const SettingsScreen());
        await tester.ensureVisible(
          find.byWidgetPredicate(
            (w) =>
                w is Text &&
                (w.data ?? '').startsWith(
                  mode == 'urdu'
                      ? 'AutiSense اسکریننگ'
                      : 'AutiSense is a screening and support app',
                ),
          ),
        );
        await tester.pumpAndSettle();
        await capture('settings');
        await tester.pumpWidget(const SizedBox());
        app.dispose();
        // Only this fixed test-owned cache directory is removed.
        await photoDir.delete(recursive: true);
      },
      skip: !enabled,
    );
  }
}
