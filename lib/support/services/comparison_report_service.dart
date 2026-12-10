import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/child_profile.dart';
import '../../models/screening_response_comparison.dart';
import '../../services/screening_dates.dart';
import 'personalized_activity_routine.dart';
import 'report_service.dart';

class ComparisonReport {
  ComparisonReport({
    required this.child,
    required this.comparison,
    required List<PersonalizedRoutine> routines,
    required this.routineIndex,
    required List<String> nextSteps,
    required this.disclaimer,
  }) : routines = List.unmodifiable(routines),
       nextSteps = List.unmodifiable(nextSteps) {
    final assessment = comparison.current;
    if (child.id != assessment.childId ||
        child.parentId != assessment.parentId ||
        routineIndex < 0 ||
        routineIndex >= routines.length ||
        routines.any((r) => r.owner != '${child.parentId}/${child.id}') ||
        !routines[routineIndex].assessmentSessionIds.contains(
          assessment.sessionId,
        )) {
      throw ArgumentError('Child, assessment and routine must match.');
    }
  }

  final ChildProfile child;
  final ScreeningResponseComparison comparison;
  final List<PersonalizedRoutine> routines;
  final int routineIndex;
  final List<String> nextSteps;
  final String disclaimer;
}

class ComparisonReportService {
  Future<void> share(
    ComparisonReport report, {
    required bool Function() isAuthorized,
  }) async {
    if (!isAuthorized()) return;
    final bytes = await generate(report).timeout(const Duration(seconds: 20));
    if (!isAuthorized()) return;
    await ReportService.shareBytes(bytes, 'AutiSense_Progress_Comparison.pdf');
  }

  Future<Uint8List> generate(ComparisonReport report) async {
    final fonts = await ReportService.loadFonts();
    final logo = await ReportService.loadLogo();
    final pdf = pw.Document(title: 'Screening Progress Comparison Report');
    final blue = PdfColor.fromHex('#1F4E79');
    final green = PdfColor.fromHex('#12633B');
    final amber = PdfColor.fromHex('#895000');
    final red = PdfColor.fromHex('#9F3341');
    final tint = PdfColor.fromHex('#EAF1F7');
    final comparison = report.comparison;
    final assessment = comparison.current;

    pw.Widget heading(String text) => pw.Header(
      level: 1,
      text: text,
      textStyle: pw.TextStyle(fontSize: 15, color: blue),
    );
    pw.Widget paragraph(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontSize: 10, lineSpacing: 2),
      ),
    );
    pw.Widget cell(String text, {PdfColor? color, bool header = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              fontSize: 9,
              color: color ?? (header ? blue : PdfColors.black),
              lineSpacing: 2,
            ),
          ),
        );
    pw.Table table(
      List<String> headers,
      List<pw.TableRow> rows,
      List<double> widths,
    ) => pw.Table(
      tableWidth: pw.TableWidth.max,
      columnWidths: {
        for (var i = 0; i < widths.length; i++)
          i: pw.FlexColumnWidth(widths[i]),
      },
      border: pw.TableBorder(horizontalInside: pw.BorderSide(color: tint)),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: tint),
          children: [for (final header in headers) cell(header, header: true)],
        ),
        ...rows,
      ],
    );
    String answer(bool value) => value ? 'Yes' : 'No';
    String label(String value) => value[0].toUpperCase() + value.substring(1);
    final name = report.child.fullName;
    final arabic = RegExp(r'[\u0600-\u06ff]').hasMatch(name);
    final age = ChildProfile.ageLabel(
      report.child.dateOfBirth,
      assessment.completedAt!.toLocal(),
    );

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(34),
          theme: pw.ThemeData.withFont(
            base: fonts[0],
            bold: fonts[0],
            fontFallback: [fonts[1]],
          ),
        ),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Image(logo, height: 46, fit: pw.BoxFit.contain),
            pw.SizedBox(height: 6),
            pw.Text(
              'Screening Progress Comparison Report',
              style: pw.TextStyle(color: blue, fontSize: 20),
            ),
            pw.Divider(color: tint),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Private - Shared only by you',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
        build: (_) => [
          heading('Child information'),
          pw.Wrap(
            spacing: 5,
            children: [
              paragraph('Child name:'),
              pw.Text(
                name,
                textDirection: arabic
                    ? pw.TextDirection.rtl
                    : pw.TextDirection.ltr,
                style: pw.TextStyle(
                  font: arabic ? fonts[1] : fonts[0],
                  fontSize: 10,
                ),
              ),
            ],
          ),
          paragraph('$age at assessment'),
          paragraph(
            'Original screening: ${ScreeningDates.display(comparison.original)}',
          ),
          paragraph('Assessment: ${ScreeningDates.display(assessment)}'),
          paragraph('Linked routine: ${report.routineIndex + 1}'),
          heading('Domain-wise comparison'),
          table(
            [
              'Domain',
              'Previous /10',
              'Current /10',
              'Positive changes',
              'Persistent concerns',
              'New concerns',
            ],
            [
              for (final domain in comparison.domains)
                pw.TableRow(
                  children: [
                    cell(label(domain.domain.name)),
                    cell('${domain.originalScore}'),
                    cell('${domain.currentScore}'),
                    cell(
                      '${domain.count(ResponseChangeStatus.improved)}',
                      color: green,
                    ),
                    cell(
                      '${domain.count(ResponseChangeStatus.persistent)}',
                      color: amber,
                    ),
                    cell(
                      '${domain.count(ResponseChangeStatus.newConcern)}',
                      color: red,
                    ),
                  ],
                ),
            ],
            [1.15, 1, 1, 1.1, 1.2, 1],
          ),
          heading('Question-wise comparison'),
          table(
            ['Question', 'Previous', 'Current', 'Response-change status'],
            [
              for (final domain in comparison.domains)
                for (final item in domain.questions)
                  pw.TableRow(
                    children: [
                      cell('Q${item.question.number}: ${item.question.text}'),
                      cell(answer(item.previous)),
                      cell(answer(item.current)),
                      cell(
                        item.status.label,
                        color: switch (item.status) {
                          ResponseChangeStatus.improved => green,
                          ResponseChangeStatus.persistent => amber,
                          ResponseChangeStatus.newConcern => red,
                          ResponseChangeStatus.unchanged => null,
                        },
                      ),
                    ],
                  ),
            ],
            [4.8, 1, 1, 2],
          ),
          heading('Routine history'),
          table(
            ['Routine', 'Start date', 'Days finalized', 'Status'],
            [
              for (final (index, routine) in report.routines.indexed)
                pw.TableRow(
                  children: [
                    cell('Routine ${index + 1}'),
                    cell(
                      routine.snapshot['startDate'] as String? ??
                          'Not recorded',
                    ),
                    cell(
                      '${List.generate(15, (i) => i + 1).where((day) => routine.finished.containsKey('$day')).length}/15',
                    ),
                    cell(routine.complete ? 'Completed' : 'In progress'),
                  ],
                ),
            ],
            [1, 1.2, 1, 1.1],
          ),
          heading('Recommended next steps'),
          for (final step in report.nextSteps) paragraph(step),
          heading('Non-diagnostic comparison'),
          paragraph(report.disclaimer),
        ],
      ),
    );
    return pdf.save();
  }
}
