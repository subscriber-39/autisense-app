import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:video_player/video_player.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'All packaged client videos initialize, play, pause, seek and dispose offline',
    (tester) async {
      final catalog = jsonDecode(
        await rootBundle.loadString('assets/exercises/catalog.json'),
      );
      final items = (catalog['activities'] as List)
          .cast<Map<String, dynamic>>();
      expect(items.length, 40);
      expect(
        items
            .where((a) => a['domain'] == 'motor' && a['videoAsset'] == null)
            .length,
        10,
      );
      final paths = items
          .map((a) => a['videoAsset'])
          .whereType<String>()
          .toSet();
      expect(paths.length, 18);
      for (final path in paths) {
        final controller = VideoPlayerController.asset(path);
        try {
          await controller.initialize().timeout(const Duration(seconds: 25));
          expect(controller.value.duration, greaterThan(Duration.zero));
          await controller.play();
          await Future<void>.delayed(const Duration(milliseconds: 450));
          await controller.pause();
          expect(controller.value.hasError, false);
          await controller.seekTo(controller.value.duration ~/ 2);
          await controller.play();
          await Future<void>.delayed(const Duration(milliseconds: 250));
          await controller.pause();
          expect(controller.value.hasError, false);
        } finally {
          await controller.dispose();
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
