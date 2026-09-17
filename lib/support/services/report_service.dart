import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';

import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/app_strings.dart';
import '../../models/screening_session.dart';
import '../../ai/models/ml_screening_result.dart';
import '../models/support_models.dart';
import 'progress_service.dart';
import '../../data/screening_questions.dart';
import '../../services/project_screening_rubric.dart';
import '../../ai/models/domain_models.dart';

class CareReport {
  const CareReport({
    required this.childName,
    required this.screenings,
    required this.support,
    required this.createdAt,
    this.results = const [],
  });
  final String childName;
  final List<ScreeningSession> screenings;
  final List<MLScreeningResult> results;
  final SupportSnapshot support;
  final DateTime createdAt;
  List<String> rubricLines(ScreeningSession session) {
    if (!session.isComplete ||
        session.questionnaireVersion != ScreeningQuestions.version) {
      return [];
    }
    try {
      final result = ProjectScreeningRubric.score(session);
      return [
        'Project screening rubric - non-diagnostic; not clinically validated or a trained ML prediction.',
        for (final e in result.scores.entries)
          '${e.key.name[0].toUpperCase()}${e.key.name.substring(1)}: ${e.value}/10 - ${ProjectScreeningRubric.band(e.value).name}',
        'Questionnaire total: ${result.total}/40',
        if (result.referral) 'Severe domain safety override: professional referral recommended, regardless of other domain scores.',
      ];
    } catch (_) {
      return [
        'Project rubric unavailable: stored answers do not match their questionnaire version.',
      ];
    }
  }

  MLScreeningResult? domainResultFor(ScreeningSession session) => results
      .where(
        (r) =>
            DomainModels.accepts(session) &&
            r.isDomainML &&
            r.parentId == session.parentId &&
            r.childId == session.childId &&
            r.sessionId == session.sessionId &&
            r.questionnaireVersion == session.questionnaireVersion,
      )
      .firstOrNull;

  List<String> get modelReportLines => [
    'AutiSense - Screening & activity summary',
    childName,
    'Generated: ${createdAt.toLocal()}',
    'AutiSense is a screening and support tool and does not provide a medical diagnosis.',
    'These results support awareness and next-step guidance.',
    'Exercise completions: ${support.totalExercises}',
    'Completed schedule-day streak: ${ProgressService().streak(support, createdAt)}',
    'Assessments completed: ${support.assessments.length}',
    for (final s in screenings) ...[
      'Screening completed: ${s.completedAt?.toLocal() ?? 'Not completed'}',
      'Questionnaire version: ${s.questionnaireVersion}',
      if (domainResultFor(s) case final MLScreeningResult result) ...[
        'Screening method: Questionnaire-based ML screening',
        for (final d in result.domains.entries)
          '${d.key.name[0].toUpperCase()}${d.key.name.substring(1)}: ${d.value.riskScore}/10 — ${d.value.predictedClass}',
        if (result.referralRecommended) 'Referral recommended.',
      ] else ...[
        'Screening method: Saved questionnaire responses',
        '${s.answers.length} answers recorded${s.isComplete ? '' : ' — incomplete'}.',
        if (s.questionnaireVersion == ScreeningQuestions.version &&
            s.classifierVersion == 'unscored-v1')
          ...rubricLines(s).where(
            (line) =>
                RegExp(r'^(Social|Speech|Cognitive|Motor):').hasMatch(line),
          ),
      ],
    ],
    for (final a in support.assessments)
      'Assessment ${a.createdAt.toLocal()}: ${a.total}/30',
    'Milestones: ${ProgressService().milestones(support, createdAt).join(', ')}',
  ];
  bool get includesDomainML =>
      screenings.any((s) => domainResultFor(s) != null);
  List<String> get lines => includesDomainML
      ? modelReportLines
      : [
          'AutiSense - screening and activity report',
          childName,
          'Generated: ${createdAt.toLocal()}',
          AppStrings.disclaimer,
          'This is not a diagnosis or evidence of treatment efficacy.',
          'Exercise completions: ${support.totalExercises}',
          'Completed schedule-day streak: ${ProgressService().streak(support, createdAt)}',
          'Assessments completed: ${support.assessments.length}',
          for (final s in screenings) ...[
            'Screening started: ${s.startedAt.toLocal()}',
            'Screening completed: ${s.completedAt?.toLocal() ?? 'Not recorded'} - ${s.answers.length}${s.questionnaireVersion == ScreeningQuestions.version ? '/40' : ''} answers',
            'Questionnaire version: ${s.questionnaireVersion}',
            ...rubricLines(s),
            if (s.provisionalSeverity != null)
              'Development placeholder result: ${s.provisionalSeverity}; stored test score ${s.totalScore ?? 'Not recorded'}. Not clinically validated.'
            else
              'Questionnaire answer collection ${s.isComplete ? 'complete' : 'incomplete'}.',
          ],
          for (final r in results) ...[
            'Questionnaire result: ${r.predictedSeverity}; ${r.modelName} ${r.modelVersion}',
            if (r.isDevelopmentResult)
              'Development placeholder classifier - not the final AI model.',
            if (r.confidenceScore != null)
              'Model output confidence: ${(r.confidenceScore! * 100).toStringAsFixed(1)}%; not a calibrated likelihood of autism.',
          ],
          'AI/model-based combined output is unavailable in this build.',
          if (results.isEmpty) 'No saved AI result included. AI availability is independent of saved answers.',
          for (final a in support.assessments) ...[
            '${a.version == 'development-v1' ? 'Development reflection' : 'Assessment'} ${a.createdAt.toLocal()}: ${a.total}/30 (${a.version})',
            a.domains.entries.map((e) => '${e.key}: ${e.value}/6').join('; '),
          ],
          if (support.assessments.any((a) => a.version == 'development-v1')) 'Development reflection questions are pending approval. Scores are not clinically validated.',
          'Assessment versions are recorded above. No automatic phase progression is applied.',
          'Milestones: ${ProgressService().milestones(support, createdAt).join(', ')}',
        ];
}

class ReportService {
  static Future<List<pw.Font>>? _fonts;
  Future<Uint8List> generate(CareReport report) async {
    final fonts = await (_fonts ??= Future.wait(
      [
        'assets/fonts/Inter.ttf',
        'assets/fonts/NotoSansArabic.ttf',
      ].map((path) async => pw.Font.ttf(await rootBundle.load(path))),
    ));
    final pdf = pw.Document();
    final logo = pw.MemoryImage(
      (await rootBundle.load('assets/branding/autisense_logo_full.png')).buffer
          .asUint8List(),
    );
    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(
          base: fonts[0],
          bold: fonts[0],
          fontFallback: [fonts[1]],
        ),
        margin: const pw.EdgeInsets.all(36),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Image(logo, height: 90, fit: pw.BoxFit.contain),
            pw.Text(
              'AUTISENSE',
              style: pw.TextStyle(
                fontSize: 11,
                color: PdfColor.fromHex('#1F4E79'),
                letterSpacing: 2,
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'Screening & activity summary',
              style: const pw.TextStyle(fontSize: 23),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              report.childName,
              textDirection:
                  RegExp(r'[\u0600-\u06ff]').hasMatch(report.childName)
                  ? pw.TextDirection.rtl
                  : pw.TextDirection.ltr,
              style: pw.TextStyle(
                font: RegExp(r'[\u0600-\u06ff]').hasMatch(report.childName)
                    ? fonts[1]
                    : fonts[0],
                fontSize: 15,
              ),
            ),
            pw.Divider(color: PdfColor.fromHex('#DCE5ED')),
            pw.SizedBox(height: 12),
          ],
        ),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Private • Shared only by you',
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
          pw.TableHelper.fromTextArray(
            headers: ['Activities', 'Current streak', 'Assessments'],
            data: [
              [
                report.support.totalExercises,
                ProgressService().streak(report.support, report.createdAt),
                report.support.assessments.length,
              ],
            ],
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#EAF1F7'),
            ),
            cellPadding: const pw.EdgeInsets.all(10),
            border: null,
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Generated: ${report.createdAt.toLocal()}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 14),
          for (final line in report.lines.skip(8))
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Text(
                line,
                style: const pw.TextStyle(fontSize: 11, lineSpacing: 4),
              ),
            ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F0F4F8'),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Text(
              report.includesDomainML
                  ? 'AutiSense is a screening and support tool and does not provide a medical diagnosis.'
                  : '${AppStrings.disclaimer}\nThis is not a diagnosis or evidence of treatment efficacy.',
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
    final shared = await Printing.sharePdf(
      bytes: bytes,
      filename: 'AutiSense_Screening_Report_$date.pdf',
    );
    if (!shared) throw StateError('PDF sharing was not completed');
  }
}
