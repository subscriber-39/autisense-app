import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../services/service_error.dart';

/// Stage-only diagnostics: never log credentials, UIDs, or child records.
void startupLog(String message) {
  if (kDebugMode) debugPrint('[startup] $message');
}

void startupFailure(String stage, Object error, StackTrace stack) {
  final detail = error is FirebaseException
      ? '${error.plugin}/${error.code}'
      : error.runtimeType.toString();
  startupLog('$stage failed ($detail)');
  if (kDebugMode) {
    debugPrintStack(
      label: '[startup] $stage stack',
      stackTrace: stack,
      maxFrames: 6,
    );
  }
}

String startupError(String stage, Object error) {
  if (error is TimeoutException) {
    return '$stage took too long. Check your connection and tap Retry. If this continues, close and reopen the app.';
  }
  if (error is FirebaseException) {
    return '$stage could not finish. ${serviceError(error)}';
  }
  if (error is UnsupportedError) {
    return '$stage is not configured for this platform. Please contact support.';
  }
  return '$stage could not finish. Please retry or contact support.';
}

/// Logs stage and elapsed time only, including failures; never the result.
Future<T> timedStartup<T>(String stage, Future<T> Function() operation) async {
  final watch = Stopwatch()..start();
  try {
    return await operation();
  } finally {
    startupLog('$stage: ${watch.elapsedMilliseconds} ms');
  }
}
