import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/app_strings.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../models/support_models.dart';
import '../services/assessment_service.dart';
import '../widgets/support_scope.dart';
import 'assessment_screen.dart';
import 'client_activity_library.dart';

class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({super.key});
  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  int? selectedDay;
  @override
  Widget build(BuildContext context) {
    final c = SupportScope.of(context);
    if (c == null) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Daily Exercises')),
        body: const Center(child: AppText('Select a child on Home first.')),
      );
    }
    final cycle = c.data.latest, now = DateTime.now();
    final days = cycle == null
        ? <int, ExerciseDay>{}
        : c.data.days[cycle.cycleId] ?? {};
    final day = selectedDay ?? cycle?.currentDay(days, now) ?? 1;
    final assessment = cycle == null
        ? null
        : c.data.assessments
              .where((a) => a.cycleId == cycle.cycleId)
              .firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const AppText('Daily Exercises')),
      body: SafeArea(
        child: ScreenContent(
          children: [
            PrimaryButton(
              label: 'Activity library',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ClientActivityLibrary(),
                ),
              ),
            ),
            const InfoCard(
              title: 'Support activities',
              message: AppStrings.disclaimer,
            ),
            if (c.loading) const LinearProgressIndicator(),
            if (c.error != null)
              InfoCard(
                title: 'Change not confirmed',
                message: c.error!,
                child: TextButton(
                  onPressed: c.load,
                  child: const AppText('Retry'),
                ),
              ),
            if (c.data.fromCache)
              const AppText('Offline copy. Reconnect to confirm changes.'),
            if (cycle == null) ...[
              const InfoCard(
                title: '15-day activity cycle',
                message: 'Each day includes 2 to 4 activities. Guided activities will be available once reviewed.',
              ),
              if (supportDevelopmentEnabled)
                const InfoCard(
                  title: 'Development content enabled',
                  message: 'These are demo cards, not therapy instructions or validated intervention content.',
                ),
              PrimaryButton(
                label: 'Start 15-day cycle',
                loading: c.busy,
                onPressed: c.loading
                    ? null
                    : () => c.action(() async {
                        final zone = await FlutterTimezone.getLocalTimezone();
                        await c.repository.start(
                          c.parentId,
                          c.childId,
                          zone.identifier,
                          null,
                        );
                      }),
              ),
            ] else ...[
              AppText(
                'Phase ${cycle.phaseLevel} · ${cycle.startDate} to ${civilDate(cycle.dayDate(15))}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (cycle.contentVersion == 'development-v1')
                const InfoCard(
                  title: 'Activities pending review',
                  message: 'Guided videos are not available for this earlier cycle. Its records do not measure treatment progress.',
                ),
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 1; i <= 15; i++)
                    ChoiceChip(
                      label: AppText('$i'),
                      selected: day == i,
                      onSelected: (_) => setState(() => selectedDay = i),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              AppText(
                'Day $day · ${days[day]?.completions.length ?? 0} of ${cycle.schedule[day - 1].length} exercises done',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: LinearProgressIndicator(
                  value:
                      (days[day]?.completions.length ?? 0) /
                      cycle.schedule[day - 1].length,
                  semanticsLabel: context.tr('Activities completed'),
                ),
              ),
              if (!cycle.unlocked(day, days, now))
                InfoCard(
                  title: day == cycle.calendarDay(now) + 1
                      ? 'Available tomorrow'
                      : 'Complete previous day first',
                  message: 'This day unlocks after the previous day is completed, or on its scheduled calendar date.',
                ),
              for (final item in cycle.schedule[day - 1])
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          item.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Chip(
                          avatar: Icon(switch (item.domain) {
                            'Speech' => LucideIcons.messageCircle,
                            'Motor' => LucideIcons.move,
                            'Cognitive' => LucideIcons.puzzle,
                            _ => LucideIcons.users,
                          }, size: 18),
                          label: AppText(item.domain),
                        ),
                        AppText('${item.minutes} minutes'),
                        AppText(item.description),
                        AppText(
                          item.videoUrl == null
                              ? 'Video unavailable'
                              : 'Video available',
                        ),
                        if (item.videoUrl != null)
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ExerciseVideoScreen(item: item),
                              ),
                            ),
                            child: const AppText('Watch video'),
                          ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const AppText('Complete'),
                          value:
                              days[day]?.completions.containsKey(item.id) ==
                              true,
                          onChanged:
                              c.busy ||
                                  !cycle.unlocked(day, days, now) ||
                                  (item.development &&
                                      !supportDevelopmentEnabled)
                              ? null
                              : (_) => c.complete(day, item.id, DateTime.now()),
                        ),
                      ],
                    ),
                  ),
                ),
              if (cycle.cycleId == 'cycle-1' &&
                  cycle.calendarDay(now) == 1 &&
                  days.isEmpty &&
                  !c.data.assessments.any((a) => a.cycleId == 'baseline'))
                PrimaryButton(
                  label: 'Optional baseline reflection',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SupportScope(
                        controller: c,
                        child: AssessmentScreen(cycle: cycle, isBaseline: true),
                      ),
                    ),
                  ),
                ),
              if (cycle.assessmentUnlocked(days, now))
                PrimaryButton(
                  label: assessment == null
                      ? 'Post-cycle reflection'
                      : 'View reflection',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SupportScope(
                        controller: c,
                        child: AssessmentScreen(
                          cycle: cycle,
                          existing: assessment,
                        ),
                      ),
                    ),
                  ),
                ),
              if (assessment != null) ...[
                const AppText(
                  'No automatic phase upgrades. Outcome policy is pending supervisor approval.',
                ),
                if (c.policy.version == 'development-assumption-v1' &&
                    SamePhaseProgression().nextPhase(
                          cycle.phaseLevel,
                          c.policy.classify(c.comparison?.percent),
                        ) !=
                        null)
                  PrimaryButton(
                    label: 'Start next same-phase demo cycle',
                    loading: c.busy,
                    onPressed: () => c.action(() async {
                      await c.repository.start(
                        c.parentId,
                        c.childId,
                        cycle.zoneId,
                        cycle,
                      );
                    }),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class ExerciseVideoScreen extends StatefulWidget {
  const ExerciseVideoScreen({super.key, required this.item});
  final ExerciseItem item;
  @override
  State<ExerciseVideoScreen> createState() => _ExerciseVideoScreenState();
}

class _ExerciseVideoScreenState extends State<ExerciseVideoScreen> {
  VideoPlayerController? player;
  String? error;
  bool loading = true;
  int attempt = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final epoch = ++attempt;
    setState(() {
      loading = true;
      error = null;
    });
    await player?.dispose();
    final next = VideoPlayerController.networkUrl(
      Uri.parse(widget.item.videoUrl!),
    );
    player = next;
    try {
      await next.initialize().timeout(const Duration(seconds: 15));
      if (mounted && epoch == attempt) setState(() => loading = false);
    } catch (_) {
      if (mounted && epoch == attempt) {
        setState(() {
          loading = false;
          error = 'Video could not load. Check your connection and retry.';
        });
      }
    }
  }

  @override
  void dispose() {
    attempt++;
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: AppText(widget.item.title)),
    body: ScreenContent(
      children: [
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          InfoCard(
            title: 'Video unavailable',
            message: error!,
            child: TextButton(onPressed: load, child: const AppText('Retry')),
          ),
        if (!loading && error == null) ...[
          AspectRatio(
            aspectRatio: player!.value.aspectRatio,
            child: VideoPlayer(player!),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                player!.value.isPlaying ? player!.pause() : player!.play();
              });
            },
            child: AppText(player!.value.isPlaying ? 'Pause' : 'Play'),
          ),
        ],
        const AppText(AppStrings.disclaimer),
      ],
    ),
  );
}

void openExercises(BuildContext context) {
  final controller = SupportScope.of(context);
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          SupportScope(controller: controller, child: const ExerciseScreen()),
    ),
  );
}
