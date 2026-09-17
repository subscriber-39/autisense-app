// Debug-only native QA, with in-memory fixtures and no Firebase initialization.
// Build explicitly with -t tool/client_preview.dart; never distribute this target.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:autism_care_app/app.dart';

import '../test/fakes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode) throw StateError('The fixture preview is debug-only.');
  final state = await signedInState();
  await state.addChild(testChild());
  await flush();
  runApp(AutismCareApp(state: state));
}
