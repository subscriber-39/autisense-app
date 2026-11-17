import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/constants/app_strings.dart';
import '../../models/screening_session.dart';
import '../../screens/referral/referral_screen.dart';
import '../../screens/screening/screening_navigation.dart';
import '../services/personalized_activity_routine.dart';
import '../services/client_activity_catalog.dart';
import '../services/parent_activity_planner.dart';
import 'client_activity_library.dart';

void routineReferral(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ReferralScreen()));
const routineSafety =
    'Do not wait until Day 15 to seek help. For loss of skills, pain, repeated falls or other significant concerns, seek prompt professional assessment. Harmless stimming should not be forcibly suppressed.';

class PersonalizedRoutineCard extends StatefulWidget {
  const PersonalizedRoutineCard({
    super.key,
    required this.owner,
    this.baselines = const [],
    this.screeningsLoading = false,
    this.store,
    this.clock,
  });
  final String owner;
  final List<ScreeningSession> baselines;
  final bool screeningsLoading;
  final PersonalizedRoutineStore? store;
  final DateTime Function()? clock;
  @override
  State<PersonalizedRoutineCard> createState() => _RoutineCardState();
}

class _RoutineCardState extends State<PersonalizedRoutineCard> {
  late final store = widget.store ?? PersonalizedRoutineStore();
  List<PersonalizedRoutine>? cycles;
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final all = await store.load(widget.owner);
      if (mounted) {
        setState(() {
          cycles = all;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Saved routine could not load. Please retry.');
      }
    }
  }

  Future<void> view(PersonalizedRoutine r) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PersonalizedRoutineScreen(
          owner: widget.owner,
          routine: r,
          store: store,
          clock: widget.clock,
        ),
      ),
    );
    await load();
  }

  Future<void> start() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final active = cycles!.where((r) => !r.complete).lastOrNull;
      if (active != null) {
        await view(active);
        return;
      }
      final baseline = ActivityTopicMatching.baseline(
        widget.baselines,
        widget.owner,
      );
      if (baseline == null) {
        throw StateError(
          'Complete a full current questionnaire screening for this child before starting a personalized routine. The Activity Library remains available.',
        );
      }
      final r = await store.start(
        widget.owner,
        baseline,
        await ClientActivityCatalog.load(),
        (widget.clock ?? DateTime.now)(),
      );
      if (mounted) await view(r);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message.toString()
              : 'Routine could not save. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> archive() async {
    try {
      final plans = await ParentActivityPlanner().load(widget.owner);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const AppText('Earlier parent-selected routines'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppText(
                    'Earlier records are retained as saved. They are not personalized screening-based routines.',
                  ),
                  if (plans.isEmpty)
                    const AppText('No earlier routines on this device.'),
                  for (var i = 0; i < plans.length; i++)
                    ExpansionTile(
                      title: AppText('Saved routine ${i + 1}'),
                      children: [
                        for (var day = 1; day <= 15; day++)
                          ListTile(
                            title: AppText('Day $day'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final id
                                    in plans[i].choices[day] ?? <String>[])
                                  FutureBuilder<Map<String, dynamic>?>(
                                    future: ParentActivityPlanner()
                                        .participation(
                                          ParentActivityPlanner().activityOwner(
                                            widget.owner,
                                            plans[i],
                                            day,
                                          ),
                                          id,
                                        ),
                                    builder: (_, saved) => Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(id),
                                        AppText(
                                          saved.hasError
                                              ? 'Saved participation unavailable.'
                                              : saved.data?['participation'] ??
                                                    'Not recorded',
                                        ),
                                        if (saved.data != null &&
                                            (saved.data!['notes'] as String)
                                                .isNotEmpty)
                                          Text(saved.data!['notes']),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const AppText('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Earlier routine records could not load. Please retry.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = cycles?.where((r) => !r.complete).lastOrNull;
    final latest = cycles?.lastOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              'Your 15-Day Activity Routine',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const AppText(
              'Suggested activities matched to individual answers in your child’s saved screening. This is not a prescribed treatment dose. Participation is optional; stop or skip if uncomfortable.',
            ),
            const AppText(
              'Saved on this device only. Cross-device synchronization is unavailable.',
            ),
            if (active != null) AppText('Day ${active.currentDay} of 15'),
            if (error != null) ...[
              AppText(error!),
              TextButton(onPressed: load, child: const AppText('Retry')),
              TextButton(
                onPressed: () => routineReferral(context),
                child: const AppText('View Referral Options'),
              ),
            ],
            if (cycles == null && error == null)
              const AppText('Loading routine...'),
            if (latest != null &&
                latest.complete &&
                routineDate((widget.clock ?? DateTime.now)())
                        .compareTo(latest.date(15)) >=
                    0)
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => RoutineFollowUpScreen(
                              owner: widget.owner,
                              routine: latest,
                              store: store,
                              clock: widget.clock,
                            ),
                          ),
                        );
                        await load();
                      },
                child: AppText(
                  latest.followUp == null
                      ? 'Review Your Child’s Progress'
                      : 'View 15-Day Follow-Up',
                ),
              ),
            FilledButton(
              onPressed:
                  cycles == null ||
                      busy ||
                      (active == null && widget.screeningsLoading)
                  ? null
                  : start,
              child: AppText(
                busy
                    ? 'Saving...'
                    : active == null
                    ? 'Start 15-day cycle'
                    : 'Continue 15-day cycle',
              ),
            ),
            for (var i = 0; i < (cycles?.length ?? 0); i++)
              if (cycles![i].complete)
                TextButton(
                  onPressed: () => view(cycles![i]),
                  child: AppText('Review saved routine ${i + 1}'),
                ),
            TextButton(
              onPressed: archive,
              child: const AppText('Earlier parent-selected routines'),
            ),
          ],
        ),
      ),
    );
  }
}

class PersonalizedRoutineScreen extends StatefulWidget {
  const PersonalizedRoutineScreen({
    super.key,
    required this.owner,
    required this.routine,
    required this.store,
    this.clock,
    this.onReferral,
  });
  final String owner;
  final PersonalizedRoutine routine;
  final PersonalizedRoutineStore store;
  final DateTime Function()? clock;
  final VoidCallback? onReferral;
  @override
  State<PersonalizedRoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<PersonalizedRoutineScreen> {
  final scroll = ScrollController();
  late PersonalizedRoutine r = widget.routine;
  late int day = r.currentDay;
  List<Map<String, dynamic>>? catalog;
  String? error;
  bool busy = false;
  DateTime get now => (widget.clock ?? DateTime.now)();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final c = await ClientActivityCatalog.load();
      final saved = await widget.store.load(widget.owner);
      final restored = saved.firstWhere((v) => v.id == r.id);
      if (mounted) {
        setState(() {
          r = restored;
          catalog = c;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Activities could not load. Please retry.');
      }
    }
  }

  Future<void> finish() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final next = await widget.store.finish(widget.owner, r.id, day, now);
      if (mounted) {
        setState(() {
          r = next;
          day = next.currentDay;
          error = null;
        });
        if (scroll.hasClients) {
          await scroll.animateTo(
            0,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Day could not save. Please retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> activity(String id) async {
    final selectedDay = day, cycleId = r.id;
    final item = catalog!.firstWhere((a) => a['id'] == id);
    final existing = r.record(day, id);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ClientActivityDetail(
          item: item,
          owner: widget.owner,
          participationLoader: () async => existing == null
              ? null
              : {
                  'participation': existing['status'],
                  'comfort': existing['comfort'],
                  'notes': existing['notes'],
                },
          participationReadOnly:
              !r.available(day, now) || r.finished.containsKey('$day'),
          participationSaver: (status, comfort, notes) async {
            r = await widget.store.record(
              widget.owner,
              cycleId,
              selectedDay,
              id,
              status: status,
              comfort: comfort,
              notes: notes,
              now: now,
            );
          },
        ),
      ),
    );
    if (mounted) await load();
  }

  Future<void> followUp() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RoutineFollowUpScreen(
          owner: widget.owner,
          routine: r,
          store: widget.store,
          clock: widget.clock,
          onReferral: widget.onReferral,
        ),
      ),
    );
    final all = await widget.store.load(widget.owner);
    if (mounted) setState(() => r = all.firstWhere((v) => v.id == r.id));
  }

  @override
  Widget build(BuildContext context) {
    final ids = r.activities(day), status = r.finished['$day']?['status'];
    final done = ids
        .where((a) => r.record(day, a)?['status'] == 'Participated')
        .length;
    final pending = ids
        .where(
          (id) => !const [
            'Participated',
            'Declined',
            'Stopped early',
            'Skipped',
          ].contains(r.record(day, id)?['status']),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const AppText('Your 15-Day Activity Routine')),
      body: SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            const AppText(
              'Areas identified for support. Suggested activities are optional, not a prescribed treatment program.',
            ),
            AppText(
              'Day $day of 15',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            AppText(r.date(day)),
            AppText('Calendar date: ${routineDate(now)}'),
            if (!r.complete) AppText('Next unfinished: Day ${r.currentDay}'),
            if (!r.complete && day != r.currentDay)
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() => day = r.currentDay),
                child: AppText('Go to unfinished Day ${r.currentDay}'),
              ),
            LinearProgressIndicator(value: r.finished.length / 15),
            AppText('${r.finished.length} of 15 days finished'),
            const AppText(
              'Day colors show participation, not clinical improvement.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var d = 1; d <= 15; d++)
                  _DayChip(
                    day: d,
                    current: day == d && r.available(d, now),
                    selected: day == d,
                    status: r.finished['$d']?['status'],
                    onTap: busy ? null : () => setState(() => day = d),
                  ),
              ],
            ),
            if (error != null) ...[
              AppText(error!),
              TextButton(onPressed: load, child: const AppText('Retry')),
            ],
            AppText(
              'Activities for Day $day',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            AppText('Activities completed: $done of ${ids.length}'),
            if (!r.available(day, now))
              const AppText(
                'You can view this day now. Participation can be recorded on its calendar date after the preceding day is finished.',
              ),
            if (status == 'completed') const AppText('Day completed'),
            if (status == 'with_skips') const AppText('Finished with skips'),
            if (catalog == null && error == null)
              const LinearProgressIndicator(),
            for (final id in ids)
              if (catalog?.any((a) => a['id'] == id) == true)
                Card(
                  child: ListTile(
                    title: Text(
                      catalog!.firstWhere((a) => a['id'] == id)['title'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          pending.contains(id)
                              ? 'Participation response needed'
                              : r.record(day, id)!['status'],
                        ),
                        if ((r.record(day, id)?['notes'] ?? '').isNotEmpty)
                          Text(r.record(day, id)!['notes']),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: busy ? null : () => activity(id),
                  ),
                ),
            FilledButton(
              onPressed: !busy && r.canFinish(day, now) ? finish : null,
              child: const AppText('Finish Day and Continue'),
            ),
            if (status == null && pending.isNotEmpty)
              AppText(
                '${pending.length} of ${ids.length} activities still need a participation response. Open each activity and tap Record participation. Offered is not a final response.',
              ),
            const AppText(
              'Record participation or a decline/skip for each activity to continue. A day with skips is shown in amber, not as fully completed.',
            ),
            if (r.complete && routineDate(now).compareTo(r.date(15)) >= 0)
              FilledButton(
                onPressed: busy ? null : followUp,
                child: const AppText('Review Your Child’s Progress'),
              ),
            const SizedBox(height: 16),
            const AppText(routineSafety),
            if ((r.snapshot['observationQuestionIds'] as List).isNotEmpty)
              const AppText(
                'Some identified topics need observation and professional assessment rather than exercise. Please discuss them with a qualified professional now.',
              ),
            TextButton(
              onPressed: widget.onReferral ?? () => routineReferral(context),
              child: const AppText('View Referral Options'),
            ),
            const AppText(AppStrings.disclaimer),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.current,
    required this.selected,
    required this.status,
    required this.onTap,
  });
  final int day;
  final bool current;
  final bool selected;
  final String? status;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = status == 'completed'
        ? (dark ? Colors.green.shade900 : Colors.green.shade100)
        : status == 'with_skips'
        ? (dark ? Colors.orange.shade900 : Colors.amber.shade100)
        : current
        ? Theme.of(context).colorScheme.primaryContainer
        : Theme.of(context).colorScheme.surface;
    return Semantics(
      selected: selected,
      label: 'Day $day ${status ?? (current ? 'current' : 'upcoming')}',
      child: ActionChip(
        key: ValueKey('routine-day-$day'),
        backgroundColor: color,
        side: selected
            ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 2)
            : null,
        avatar: status == 'completed'
            ? Icon(
                Icons.check,
                size: 18,
                color: dark ? Colors.white : Colors.green.shade900,
              )
            : status == 'with_skips'
            ? const Icon(Icons.remove, size: 18)
            : null,
        label: AppText(
          'Day $day',
          style: TextStyle(
            color: status != null
                ? (dark ? Colors.white : Colors.black87)
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
        onPressed: onTap,
      ),
    );
  }
}

class RoutineFollowUpScreen extends StatefulWidget {
  const RoutineFollowUpScreen({
    super.key,
    required this.owner,
    required this.routine,
    required this.store,
    this.clock,
    this.onReferral,
  });
  final String owner;
  final PersonalizedRoutine routine;
  final PersonalizedRoutineStore store;
  final DateTime Function()? clock;
  final VoidCallback? onReferral;
  @override
  State<RoutineFollowUpScreen> createState() => _FollowUpState();
}

class _FollowUpState extends State<RoutineFollowUpScreen> {
  late PersonalizedRoutine r = widget.routine;
  final answers = <String, bool>{};
  final observations = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    observations.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final next = await widget.store.followUp(
        widget.owner,
        r.id,
        answers,
        observations.text,
        (widget.clock ?? DateTime.now)(),
      );
      if (mounted) setState(() => r = next);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Follow-up could not save. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final follow = r.followUp;
    final changed = follow == null
        ? 0
        : r.questions
              .where((q) => follow['answers'][q['id']] != q['response'])
              .length;
    return Scaffold(
      appBar: AppBar(title: const AppText('15-Day Follow-Up')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const AppText(
              'A focused developmental check-in, not a new diagnosis. These responses cannot establish clinical improvement or whether the routine was effective.',
            ),
            if (follow != null) ...[
              AppText('Activities completed: ${r.completedActivities}'),
              AppText('Questions reviewed: ${r.questions.length}'),
              AppText('Responses changed: $changed'),
              AppText('Responses unchanged: ${r.questions.length - changed}'),
            ],
            for (final q in r.questions)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${q['domain'].toString()[0].toUpperCase()}${q['domain'].toString().substring(1)} Q${(q['number'] - 1) % 10 + 1}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(q['text'], textDirection: TextDirection.ltr),
                      AppText(
                        'Initial response: ${q['response'] ? 'Yes' : 'No'}',
                      ),
                      if (follow == null)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final value in [true, false])
                              ChoiceChip(
                                key: ValueKey('${q['id']}-$value'),
                                label: AppText(value ? 'Yes' : 'No'),
                                selected: answers[q['id']] == value,
                                onSelected: busy
                                    ? null
                                    : (_) => setState(
                                        () => answers[q['id']] = value,
                                      ),
                              ),
                          ],
                        )
                      else ...[
                        AppText(
                          'Follow-up response: ${follow['answers'][q['id']] ? 'Yes' : 'No'}',
                        ),
                        AppText(
                          follow['answers'][q['id']] == q['response']
                              ? 'Response unchanged'
                              : 'Response changed',
                        ),
                        if (follow['answers'][q['id']] != q['response'])
                          AppText(
                            follow['answers'][q['id']] == q['concernResponse']
                                ? 'Response moved toward the questionnaire-defined concern response.'
                                : 'Response moved away from the questionnaire-defined concern response.',
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            if (follow == null) ...[
              TextField(
                controller: observations,
                maxLength: 2000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Parent observations (optional)',
                ),
              ),
              if (error != null) AppText(error!),
              FilledButton(
                onPressed: busy || answers.length != r.questions.length
                    ? null
                    : save,
                child: const AppText('Save follow-up'),
              ),
            ] else ...[
              const AppText('Parent observations'),
              Text(follow['observations']),
              if (r.hasRemainingConcerns)
                const AppText(
                  'Some developmental concerns are still present. Consider discussing these observations with your child’s pediatrician or a qualified developmental specialist.',
                ),
            ],
            const AppText(
              'You may discuss these records with a pediatrician, developmental specialist, speech-language professional, occupational or physical therapist, or a qualified child psychologist/psychiatrist when appropriate.',
            ),
            TextButton(
              onPressed: widget.onReferral ?? () => routineReferral(context),
              child: const AppText('View Referral Options'),
            ),
            TextButton(
              onPressed: () => openScreening(context),
              child: const AppText(
                'Start a separate full 40-question screening',
              ),
            ),
            const AppText(AppStrings.disclaimer),
          ],
        ),
      ),
    );
  }
}
