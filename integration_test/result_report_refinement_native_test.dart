// Isolated Android presentation/PDF fixtures; no Firebase writes or model switch.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:autism_care_app/screens/screening/ml_result_screen.dart';
import 'package:autism_care_app/models/screening_session.dart';
import 'package:autism_care_app/widgets/info_card.dart';
import 'package:autism_care_app/support/models/support_models.dart';
import 'package:autism_care_app/support/services/report_service.dart';

import '../test/build7_ml_test.dart' show newMLSession, fixtureDomainResult;
import '../test/phase_five_test.dart' show host;
import '../test/result_report_refinement_test.dart' show forbiddenReportTerms;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in ['normal', 'dark', 'large', 'urdu']) {
    testWidgets('Android result bars and complete PDF: $mode', (tester) async {
      final session = newMLSession([1, 3, 7, 8]);
      final result = fixtureDomainResult(session);
      final before = result.toMap();
      final dir = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/result-report-feedback-final',
      );
      await dir.create(recursive: true);
      await tester.pumpWidget(
        host(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 800),
              textScaler: TextScaler.linear(mode == 'large' ? 2 : 1),
            ),
            child: Center(
              child: SizedBox(
                width: 360,
                child: ScreenContent(
                  children: [MLResultDetails(result: result)],
                ),
              ),
            ),
          ),
          dark: mode == 'dark',
          locale: Locale(mode == 'urdu' ? 'ur' : 'en'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNWidgets(4));
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
      await File('${dir.path}/$mode-top.png')
          .writeAsBytes(await binding.takeScreenshot('$mode-top'));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await File('${dir.path}/$mode-bottom.png')
          .writeAsBytes(await binding.takeScreenshot('$mode-bottom'));
      expect(result.toMap(), before);
      if (mode == 'normal' || mode == 'urdu') {
        final report = CareReport(
          childName: mode == 'urdu' ? '\u0639\u0644\u06cc' : 'Sample child',
          dateOfBirth: DateTime(2022, 9, 16),
          screenings: [
            session,
            if (mode == 'normal')
              ScreeningSession.fromMap({
                ...session.toMap(),
                'sessionId': 'historical',
                'questionnaireVersion': 'historical-v1',
                'classifierVersion': 'unscored-v1',
                'totalScore': 42,
                'provisionalSeverity': 'Moderate',
              }),
          ],
          results: [result],
          support: const SupportSnapshot(),
          createdAt: DateTime(2026, 11, 11),
        );
        final text = report.lines.join('\n');
        for (final term in forbiddenReportTerms) {
          expect(text.toLowerCase(), isNot(contains(term)), reason: term);
        }
        expect(text, contains(CareReport.referralGuidance));
        final bytes = await ReportService().generate(report);
        expect(bytes.take(4), [37, 80, 68, 70]);
        await File('${dir.path}/$mode-report.pdf').writeAsBytes(bytes);
        var pages = 0;
        await for (final page in Printing.raster(bytes, dpi: 96)) {
          expect(page.width, greaterThan(0));
          await File('${dir.path}/$mode-pdf-${++pages}.png')
              .writeAsBytes(await page.toPng());
        }
        expect(pages, greaterThan(0));
        await File('${dir.path}/$mode-report.txt').writeAsString(text);
        // ignore: avoid_print
        print('Report $mode: $pages pages rasterized, ${bytes.length} bytes');
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
