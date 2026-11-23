// Explicit opt-in, read-only signed-in emulator QA. Never creates/edits records.
// Run with --no-uninstall to preserve the existing account and private baseline.
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:autism_care_app/firebase_options.dart';
import 'package:autism_care_app/ai/classifiers/screening_classifier.dart';
import 'package:autism_care_app/ai/models/ensemble_models.dart';
import 'package:autism_care_app/ai/models/ml_screening_result.dart';
import 'package:autism_care_app/ai/services/ai_inference_service.dart';
import 'package:autism_care_app/ai/services/ml_result_controller.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/services/firestore_service.dart';

class _NoInference implements ScreeningClassifier {
  int calls = 0;
  @override
  Future<MLScreeningResult> classify(ScreeningSession session) async {
    calls++;
    throw StateError('Saved result must not run inference');
  }
}

Object? _canonical(Object? value) {
  if (value is Timestamp) return [value.seconds, value.nanoseconds];
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('AUTISENSE_RUN_LIVE_READBACK');
  const after = bool.fromEnvironment('AUTISENSE_LIVE_READBACK_AFTER');
  testWidgets(
    'Signed-in server readback preserves history and saved provenance',
    (tester) async {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final user = await FirebaseAuth.instance.authStateChanges().first.timeout(
        const Duration(seconds: 20),
      );
      expect(user != null, true, reason: 'Existing signed-in account required');
      final db = FirebaseFirestore.instance;
      final parent = db.collection('parents').doc(user!.uid);
      expect(
        (await parent.get(const GetOptions(source: Source.server))).exists,
        true,
      );
      final children = await parent
          .collection('children')
          .get(const GetOptions(source: Source.server));
      final qa = children.docs.where(
        (doc) => doc.data()['fullName'] == 'Build 7 QA Edited',
      );
      expect(qa.length, 1, reason: 'Use only the existing synthetic QA child');
      final sessions = await qa.single.reference
          .collection('screening_sessions')
          .get(const GetOptions(source: Source.server));
      final fingerprints = <String, String>{};
      final ensemble = <ScreeningSession>[];
      var historical = 0;
      for (final doc in sessions.docs) {
        final data = doc.data();
        final key = sha256.convert(utf8.encode(doc.reference.path)).toString();
        fingerprints[key] = sha256
            .convert(utf8.encode(jsonEncode(_canonical(data))))
            .toString();
        final result = await doc.reference
            .collection('ml_results')
            .doc('questionnaire')
            .get(const GetOptions(source: Source.server));
        if (result.exists) {
          fingerprints['$key/result'] = sha256
              .convert(utf8.encode(jsonEncode(_canonical(result.data()))))
              .toString();
        }
        if (data['classifierVersion'] == EnsembleModels.sessionMethod) {
          ensemble.add(ScreeningSession.fromMap(data));
        } else if (data['isComplete'] == true) {
          historical++;
        }
      }
      final directory = await getApplicationDocumentsDirectory();
      final baseline = File(
        '${directory.path}/build8-live-history-baseline.json',
      );
      if (!after) {
        expect(historical, greaterThanOrEqualTo(2));
        await baseline.writeAsString(jsonEncode(fingerprints));
        debugPrint(
          'Live read-only baseline: historical=$historical; ensemble=0',
        );
        return;
      }
      expect(await baseline.exists(), true);
      final previous = jsonDecode(await baseline.readAsString()) as Map;
      for (final entry in previous.entries) {
        expect(
          fingerprints[entry.key] == entry.value,
          true,
          reason: 'Previously saved record must remain byte-equivalent',
        );
      }
      final added = ensemble.where((s) {
        final path =
            '${qa.single.reference.path}/screening_sessions/${s.sessionId}';
        return !previous.containsKey(
          sha256.convert(utf8.encode(path)).toString(),
        );
      }).toList();
      expect(
        added.length,
        1,
        reason: 'Exactly one new authorized QA screening',
      );
      final session = added.single;
      expect(session.isComplete && session.answers.length == 40, true);
      final classifier = _NoInference();
      final controller = MLResultController(
        session: session,
        store: FirebaseFirestoreService(db),
        inference: AIInferenceService(classifier: classifier),
        isAuthorized: () => FirebaseAuth.instance.currentUser?.uid == user.uid,
      );
      await controller.run();
      expect(controller.status, MLResultStatus.ready);
      expect(classifier.calls, 0);
      final result = controller.result!;
      expect(result.resultMethod, EnsembleModels.resultMethod);
      expect(result.domains.length, 4);
      for (final entry in result.domains.entries) {
        expect(entry.value.modelArtifactHash, EnsembleModels.hashes[entry.key]);
      }
      final report = {
        'parentRead': true,
        'qaChildRead': true,
        'newCompleteEnsembleSessions': ensemble.length,
        'historicalCompleteSessions': historical,
        'previousDocumentsUnchanged': true,
        'resultMethod': result.resultMethod,
        'rebuiltHashesMatch': true,
        'reloadInferenceCalls': classifier.calls,
      };
      await File('${directory.path}/build8-live-readback.json')
          .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
      debugPrint('Live read-only verification: ${jsonEncode(report)}');
      controller.dispose();
    },
    skip: !enabled,
  );
}
