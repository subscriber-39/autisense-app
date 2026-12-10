import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/child_profile.dart';
import '../../models/screening_session.dart';
import '../../ai/models/ml_screening_result.dart';
import '../../ai/models/questionnaire_result_contract.dart';
import '../models/support_models.dart';
import 'progress_service.dart';
import '../../services/screening_dates.dart';

class ReportSection {
  const ReportSection(this.title, this.lines, {this.rows = const []});
  final String title;
  final List<String> lines;
  final List<List<String>> rows;
}

class CareReport {
  const CareReport({
    required this.childName,
    required this.screenings,
    required this.support,
    required this.createdAt,
    this.dateOfBirth,
    this.results = const [],
    this.metrics,
  });
  static const disclaimer =
      'AutiSense is a screening and support tool. It does not provide a medical '
      "diagnosis. If you have concerns about your child's development, please "
      'consult a qualified healthcare professional.';
  static const referralGuidance =
      "Based on these screening results, discussing your child's development "
      'with a qualified healthcare or developmental professional is recommended.';
  final String childName;
  final DateTime? dateOfBirth;
  final List<ScreeningSession> screenings;
  final List<MLScreeningResult> results;
  final SupportSnapshot support;
  final ProgressMetrics? metrics;
  final DateTime createdAt;
  String _age(DateTime birth) {
    final months = ChildProfile.ageInMonths(birth, createdAt);
    final years = months ~/ 12, remaining = months % 12;
    return '$years ${years == 1 ? 'year' : 'years'} $remaining ${remaining == 1 ? 'month' : 'months'}';
  }

  String _date(DateTime value) {
    // The report remains English, without changing application locale state.
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final date = value.toLocal();
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  MLScreeningResult? domainResultFor(ScreeningSession session) => results
      .where(
        (r) =>
            QuestionnaireResults.accepts(session) &&
            r.isDomainML &&
            r.metadataVersion == session.classifierVersion &&
            r.parentId == session.parentId &&
            r.childId == session.childId &&
            r.sessionId == session.sessionId &&
            r.questionnaireVersion == session.questionnaireVersion,
      )
      .firstOrNull;

  // Read stored results only. Never rescore history or expose model metadata.
  List<String> _screeningLines(ScreeningSession session) {
    final saved = domainResultFor(session);
    final legacy = results
        .where(
          (r) =>
              !r.isDevelopmentResult &&
              !r.isDomainML &&
              r.parentId == session.parentId &&
              r.childId == session.childId &&
              r.sessionId == session.sessionId &&
              r.questionnaireVersion == session.questionnaireVersion,
        )
        .firstOrNull;
    const labels = ['Low', 'No ASD Indicators', 'Mild', 'Moderate', 'Severe'];
    return [
      'Screening date: ${session.isComplete ? ScreeningDates.display(session) : 'Not recorded'}',
      'Status: ${session.isComplete ? 'Completed' : 'In progress'}',
      if (saved != null) ...[
        if (saved.referralRecommended) 'Referral recommended.',
      ] else ...[
        '${session.answers.length} answers recorded.',
        if (legacy != null && labels.contains(legacy.predictedSeverity))
          'Recorded result: ${legacy.predictedSeverity}'
        else if (session.questionnaireVersion != 'development-v1' &&
            session.questionnaireVersion != 'autisense_screening_10x4_v1' &&
            session.totalScore != null) ...[
          // Unknown old versions: preserve recorded values without guessing a denominator.
          'Recorded score: ${session.totalScore}',
          if (labels.contains(session.provisionalSeverity))
            'Recorded result: ${session.provisionalSeverity}',
        ] else
          'A result summary is not available for this screening. Your answers remain saved.',
      ],
    ];
  }

  List<ReportSection> get sections => [
    ReportSection('Child Information', [
      'Child name: $childName',
      if (dateOfBirth != null) ...[
        'Date of birth: ${_date(dateOfBirth!)}',
        if (!dateOfBirth!.isAfter(createdAt))
          'Age at report date: ${_age(dateOfBirth!)}',
      ],
      'Report date: ${_date(createdAt)}',
    ]),
    if (screenings.isEmpty)
      const ReportSection('Screening Summary', ['No screenings recorded.']),
    for (final session in screenings)
      ReportSection(
        'Screening Summary',
        _screeningLines(session),
        rows: [
          if (domainResultFor(session) case final MLScreeningResult result)
            for (final entry in result.domains.entries)
              [
                '${entry.key.name[0].toUpperCase()}${entry.key.name.substring(1)}',
                '${entry.value.riskScore}/10',
                entry.value.predictedClass,
              ],
        ],
      ),
    ReportSection('Overall Guidance', [
      if (screenings.any(
        (s) => domainResultFor(s)?.referralRecommended == true,
      ))
        referralGuidance
      else
        'Screening can help you understand areas where your child may benefit from support. Discuss any concerns with a qualified healthcare professional.',
    ]),
    ReportSection('Activity Summary', [
      'Activities completed: ${metrics?.activities ?? support.totalExercises}',
      'Current streak: ${metrics?.streak ?? 0} days',
      for (final a in support.assessments)
        'Recorded check-in score (${_date(a.createdAt)}): ${a.total}/30',
      if (support.assessments.isNotEmpty) 'Check-in scores are saved for review and do not indicate improvement or a change in care.',
      if (ProgressService().milestones(support, createdAt).isNotEmpty)
        'Milestones: ${ProgressService().milestones(support, createdAt).join(', ')}',
    ]),
  ];
  List<String> get lines => [
    'AutiSense',
    'Screening Report',
    for (final section in sections) ...[
      section.title,
      ...section.lines,
      for (final row in section.rows) ...[
        row[0],
        'Score: ${row[1]}',
        'Result: ${row[2]}',
      ],
    ],
    disclaimer,
  ];
}

class ReportService {
  static Future<List<pw.Font>>? _fonts;
  static Future<List<pw.Font>> loadFonts() => _fonts ??= Future.wait(
    [
      'assets/fonts/Inter.ttf',
      'assets/fonts/NotoSansArabic.ttf',
    ].map((path) async => pw.Font.ttf(await rootBundle.load(path))),
  );

  static Future<pw.MemoryImage> loadLogo() async => pw.MemoryImage(
    (await rootBundle.load('assets/branding/autisense_logo_full.png')).buffer
        .asUint8List(),
  );
  Future<Uint8List> generate(CareReport report) async {
    final fonts = await loadFonts();
    final pdf = pw.Document();
    final logo = await loadLogo();
    final blue = PdfColor.fromHex('#1F4E79');
    pw.Widget paragraph(String line) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Text(
        line,
        textDirection: RegExp(r'[\u0600-\u06ff]').hasMatch(line)
            ? pw.TextDirection.rtl
            : pw.TextDirection.ltr,
        style: pw.TextStyle(
          font: RegExp(r'[\u0600-\u06ff]').hasMatch(line) ? fonts[1] : fonts[0],
          fontSize: 11,
          lineSpacing: 2,
        ),
      ),
    );
    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          theme: pw.ThemeData.withFont(
            base: fonts[0],
            bold: fonts[0],
            fontFallback: [fonts[1]],
          ),
          margin: const pw.EdgeInsets.all(32),
          buildBackground: (_) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: PdfColors.white),
          ),
        ),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Image(logo, height: 45, fit: pw.BoxFit.contain),
            pw.SizedBox(height: 8),
            pw.Text(
              'AUTISENSE',
              style: pw.TextStyle(fontSize: 11, color: blue, letterSpacing: 2),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              'Screening Report',
              style: const pw.TextStyle(fontSize: 21),
            ),
            pw.Divider(color: PdfColor.fromHex('#DCE5ED')),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Private - Shared only by you',
                style: const pw.TextStyle(fontSize: 9),
              ),
              pw.Text(
                '${context.pageNumber} / ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            ],
          ),
        ),
        build: (_) => [
          for (final section in report.sections) ...[
            // Keep each heading with its first line across page breaks.
            pw.Inseparable(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Header(
                    level: 1,
                    text: section.title,
                    textStyle: pw.TextStyle(fontSize: 15, color: blue),
                  ),
                  if (section.lines.isNotEmpty) paragraph(section.lines.first),
                ],
              ),
            ),
            for (final line in section.lines.skip(1)) paragraph(line),
            if (section.rows.isNotEmpty)
              pw.TableHelper.fromTextArray(
                headers: ['Area', 'Score', 'Result'],
                data: section.rows,
                headerDecoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#EAF1F7'),
                ),
                cellPadding: const pw.EdgeInsets.all(8),
                border: null,
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.center,
                  2: pw.Alignment.centerLeft,
                },
              ),
            pw.SizedBox(height: 5),
          ],
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F0F4F8'),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Text(
              CareReport.disclaimer,
              style: const pw.TextStyle(fontSize: 10, lineSpacing: 3),
            ),
          ),
        ],
      ),
    );
    return pdf.save();
  }

  Future<void> share(CareReport report, {bool Function()? isAuthorized}) async {
    final bytes = await generate(report).timeout(const Duration(seconds: 20));
    if (isAuthorized != null && !isAuthorized()) return;
    final date = report.createdAt.toLocal().toIso8601String().split('T').first;
    await shareBytes(bytes, 'AutiSense_Screening_Report_$date.pdf');
  }

  static Future<void> shareBytes(Uint8List bytes, String filename) async {
    final shared = await Printing.sharePdf(bytes: bytes, filename: filename);
    if (!shared) throw StateError('PDF sharing was not completed');
  }
}
