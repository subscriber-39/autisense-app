import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:video_player/video_player.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';

import '../test/phase_five_test.dart' show host;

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

  testWidgets(
    'Embedded activity player exposes play, seek, replay and fullscreen without resetting form',
    (tester) async {
      final catalog = jsonDecode(
        await rootBundle.loadString('assets/exercises/catalog.json'),
      );
      final item = (catalog['activities'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((value) => value['videoAsset'] != null);
      await tester.pumpWidget(
        host(
          ClientActivityDetail(
            item: item,
            owner: 'build14-video/fixture',
            participationLoader: () async => null,
          ),
        ),
      );
      for (var i = 0; i < 250; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find
            .byKey(const ValueKey('activity-video-play-pause'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(
        find.byKey(const ValueKey('activity-video-play-pause')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.widgetWithText(ChoiceChip, 'Participated'),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Participated'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('activity-video-play-pause')),
      );
      await tester.tap(find.byKey(const ValueKey('activity-video-play-pause')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('activity-video-play-pause')));
      final progress = find.byKey(const ValueKey('activity-video-progress'));
      final box = tester.getRect(progress);
      await tester.tapAt(Offset(box.left + box.width * .7, box.center.dy));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('activity-video-replay')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('activity-video-fullscreen')));
      await tester.pumpAndSettle();
      expect(find.text('Supporting video'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Participated'))
            .selected,
        true,
      );
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
