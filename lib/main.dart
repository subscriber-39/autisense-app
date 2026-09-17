import 'package:flutter/material.dart';

import 'app.dart';
import 'services/firebase_bootstrap.dart';
import 'state/app_state.dart';
import 'core/startup/startup_diagnostics.dart';
export 'app.dart';

void main() {
  final firstFrame = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  startupLog('Dart entry to binding: ${firstFrame.elapsedMilliseconds} ms');
  WidgetsBinding.instance.addPostFrameCallback((_) {
    startupLog(
      'Dart entry to first frame: ${firstFrame.elapsedMilliseconds} ms',
    );
  });
  // Dispatch the native handshake before building the first Flutter frame.
  Future<AppState>? first = initializeFirebaseServices();
  runApp(
    AutismCareApp(
      startupGrace: const Duration(seconds: 8),
      initializeServices: () {
        final pending = first;
        first = null;
        return pending ?? initializeFirebaseServices();
      },
    ),
  );
}
