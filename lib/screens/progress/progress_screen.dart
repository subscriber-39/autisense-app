import 'dart:async';

import '../../widgets/cards/metric_card.dart';
import '../../services/screening_dates.dart';
import '../../widgets/cards/glass_card.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../screening/screening_history.dart';
import '../../support/widgets/support_scope.dart';
import '../../support/services/progress_service.dart';
import '../../support/services/report_service.dart';
import '../../support/screens/exercise_screen.dart';
import '../../ai/models/ml_screening_result.dart';
import '../../support/widgets/local_activity_progress.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.onNavigate});
  final ValueChanged<int>? onNavigate;
  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  bool exporting = false;
  String? exportError;
  Timer? _calendarRefresh;
  String? _assessmentKey;
  Future<int>? _assessmentCount;
  @override
  void initState() {
    super.initState();
    _calendarRefresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _calendarRefresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), c = SupportScope.of(context);
    if (c == null) {
      return const ScreenContent(
        children: [
          InfoCard(
            title: 'No child selected',
            message: 'Register or select your child on Home to view progress.',
          ),
        ],
      );
    }
    final data = c.data,
        now = DateTime.now(),
        last = data.assessments.lastOrNull;
    final candidates = app.sessions
        .where((s) => s.isComplete && !app.isScreeningSavePending(s.sessionId))
        .toList();
    final countKey =
        '${c.parentId}/${c.childId}/${app.screeningResultRevision}/${candidates.map((s) => s.sessionId).join(',')}';
    if (_assessmentKey != countKey) {
      _assessmentKey = countKey;
      _assessmentCount = app.countCycleAssessments(
        c.parentId,
        c.childId,
        candidates,
      );
    }
    final metrics = ProgressMetrics.fromSnapshot(
      data,
      app.personalizedCompletedCount,
      app.childStreak,
    );
    final cycle = data.latest;
    final scheduled =
        cycle?.schedule.fold<int>(0, (sum, day) => sum + day.length) ?? 0;
    final completed = cycle == null
        ? 0
        : (data.days[cycle.cycleId]?.values.fold<int>(
                0,
                (sum, day) => sum + day.completions.length,
              ) ??
              0);
    final completion = scheduled == 0
        ? 0.0
        : (completed / scheduled).clamp(0.0, 1.0);
    final latestDate = ScreeningDates.latest(
      app.sessions.where((s) => !app.isScreeningSavePending(s.sessionId)),
      parentId: c.parentId,
      childId: c.childId,
      now: now,
    );
    return ScreenContent(
      children: [
        AppText(
          'Progress for ${app.selectedChild!.fullName}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const AppText(
          'Activity records and reflections help you track participation. They do not measure clinical improvement.',
        ),
        if (c.loading) const LinearProgressIndicator(),
        const AppText(
          'Current streak counts consecutive calendar days you view this child in the app.',
        ),
        LocalActivityProgress(
          owner: '${app.user?.uid}/${app.selectedChild!.id}',
        ),
        if (c.error != null)
          InfoCard(
            title: 'Progress unavailable',
            message: c.error!,
            child: TextButton(onPressed: c.load, child: const AppText('Retry')),
          ),
        if (data.fromCache)
          const AppText(
            'Showing saved records. Connect to the internet to check for updates.',
          ),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 12,
            children: [
              for (final metric in [
                (
                  context.number(metrics.activities),
                  'Activities completed',
                  LucideIcons.circleCheck,
                ),
                (
                  '${context.number(metrics.streak)} ${context.tr(metrics.streak == 1 ? 'day' : 'days')}',
                  'Current streak',
                  LucideIcons.flame,
                ),
                (
                  latestDate == null
                      ? '—'
                      : context.number(
                          ScreeningDates.elapsedDays(latestDate, now),
                        ),
                  'Days since screening',
                  LucideIcons.calendarDays,
                ),
              ])
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(14) > 21
                      ? box.maxWidth
                      : (box.maxWidth - 12) / 2,
                  child: MetricCard(
                    value: metric.$1,
                    label: metric.$2,
                    icon: metric.$3,
                  ),
                ),
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(14) > 21
                    ? box.maxWidth
                    : (box.maxWidth - 12) / 2,
                child: FutureBuilder<int>(
                  key: ValueKey(countKey),
                  future: _assessmentCount,
                  builder: (context, snapshot) => MetricCard(
                    value: snapshot.hasData
                        ? context.number(snapshot.data!)
                        : '—',
                    label: 'Assessments',
                    icon: LucideIcons.clipboardList,
                  ),
                ),
              ),
            ],
          ),
        ),
        PrimaryButton(
          label: 'Daily Exercises',
          onPressed: () => openExercises(context),
        ),
        AppText(
          'Assessment score over time',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (data.assessments.isEmpty)
          const AppText('Complete a cycle reflection to see a chart.')
        else ...[
          GlassCard(
            child: SizedBox(
              height: 180,
              child: CustomPaint(
                painter: _ScoreChart(
                  data.assessments.map((a) => a.total.toDouble()).toList(),
                  Theme.of(context).colorScheme.secondary,
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          for (final a in data.assessments)
            AppText(
              '${a.createdAt.toLocal().toString().split(' ').first}: ${a.total}/30 (${a.version})',
            ),
        ],
        if (last != null) ...[
          const SizedBox(height: 16),
          AppText(
            'Latest domain scores',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final e in last.domains.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText('${e.key}: ${e.value}/6'),
                  LinearProgressIndicator(
                    value: e.value / 6,
                    semanticsLabel: e.key,
                  ),
                ],
              ),
            ),
        ],
        if (data.latest != null) ...[
          const AppText('Latest cycle activity'),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  'Cycle completion: ${context.number((completion * 100).round())}%',
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: completion,
                  semanticsLabel: context.tr('Latest cycle activity'),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 4,
            children: [
              for (var d = 1; d <= 15; d++)
                Chip(
                  label: AppText('$d'),
                  avatar: Icon(
                    data.days[data.latest!.cycleId]?[d]?.complete(
                              data.latest!.schedule[d - 1].length,
                            ) ==
                            true
                        ? LucideIcons.check
                        : LucideIcons.circle,
                    size: 15,
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        ScreeningHistory(onNavigate: widget.onNavigate),
        const InfoCard(
          title: 'Private report export',
          message: 'A report includes this child’s screening and activity records. It is generated on-device only when you choose Export. Review the share destination before sending.',
        ),
        if (exportError != null) AppText(exportError!),
        if (Localizations.localeOf(context).languageCode == 'ur')
          const AppText(
            'PDF reports currently use English. Urdu names are preserved; Urdu report layout is awaiting review.',
          ),
        PrimaryButton(
          label: 'Export screening and progress PDF',
          loading: exporting,
          onPressed: app.loadingSessions || c.loading
              ? null
              : () async {
                  final child = app.selectedChild!,
                      sessions = List.of(app.sessions),
                      uid = app.user!.uid;
                  setState(() {
                    exporting = true;
                    exportError = null;
                  });
                  try {
                    final currentSupport = await c.repository
                        .load(uid, child.id)
                        .timeout(const Duration(seconds: 15));
                    final currentMetrics = await ProgressMetrics.read(
                      currentSupport,
                      uid,
                      child.id,
                      streaks: app.streaks,
                      routines: app.personalizedRoutines,
                    ).timeout(const Duration(seconds: 15));
                    final loaded = await Future.wait(
                      sessions
                          .where((s) => s.isComplete)
                          .map(app.store.loadMLResult),
                    ).timeout(const Duration(seconds: 15));
                    final results = loaded
                        .whereType<MLScreeningResult>()
                        .toList();
                    if (!mounted ||
                        app.user?.uid != uid ||
                        app.selectedChild?.id != child.id) {
                      return;
                    }
                    await ReportService()
                        .share(
                          CareReport(
                            childName: child.fullName,
                            dateOfBirth: child.dateOfBirth,
                            screenings: sessions,
                            support: currentSupport,
                            metrics: currentMetrics,
                            createdAt: DateTime.now(),
                            results: results,
                          ),
                          isAuthorized: () =>
                              mounted &&
                              app.user?.uid == uid &&
                              app.selectedChild?.id == child.id,
                        )
                        .timeout(const Duration(seconds: 30));
                  } catch (_) {
                    if (mounted) {
                      setState(
                        () => exportError = 'Report generation or sharing failed. Check your connection and retry.',
                      );
                    }
                  } finally {
                    if (mounted) setState(() => exporting = false);
                  }
                },
        ),
      ],
    );
  }
}

class _ScoreChart extends CustomPainter {
  _ScoreChart(this.values, this.color, this.axisColor);
  final Color color, axisColor;
  final List<double> values;
  @override
  void paint(Canvas canvas, Size size) {
    for (final score in [0, 15, 30]) {
      final y = size.height - 22 - score / 30 * (size.height - 38);
      canvas.drawLine(
        Offset(30, y),
        Offset(size.width - 8, y),
        Paint()..color = axisColor.withValues(alpha: .15),
      );
      final label = TextPainter(
        text: TextSpan(
          text: '$score',
          style: TextStyle(fontSize: 11, color: axisColor, fontFamily: 'Inter'),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(0, y - 7));
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x =
              30 +
              (values.length == 1 ? 0 : i / (values.length - 1)) *
                  (size.width - 38),
          y = size.height - 22 - values[i] / 30 * (size.height - 38);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4, Paint()..color = color);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ScoreChart old) =>
      old.values != values || old.color != color || old.axisColor != axisColor;
}
