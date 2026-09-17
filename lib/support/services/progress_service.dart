import 'package:timezone/timezone.dart' as tz;

import '../models/support_models.dart';

class ProgressService {
  int streak(SupportSnapshot data, DateTime now, {bool longest = false}) {
    final eligible = <DateTime, bool>{};
    DateTime? today;
    for (final cycle in data.cycles) {
      today = civilDay(tz.TZDateTime.from(now, cycle.zone));
      for (var day = 1; day <= 15; day++) {
        final date = civilDay(cycle.dayDate(day));
        if (date.isAfter(today)) continue;
        eligible[date] =
            (eligible[date] ?? true) &&
            (data.days[cycle.cycleId]?[day]?.complete(
                  cycle.schedule[day - 1].length,
                ) ==
                true);
      }
    }
    final dates = eligible.keys.toList()..sort((a, b) => b.compareTo(a));
    var streak = 0, maximum = 0;
    for (final date in dates) {
      if (date == today && eligible[date] != true) continue;
      if (eligible[date] != true) {
        if (!longest) break;
        streak = 0;
      } else {
        streak++;
        if (streak > maximum) maximum = streak;
      }
    }
    return longest ? maximum : streak;
  }

  Set<String> milestones(SupportSnapshot data, DateTime now) => {
    if (data.assessments.isNotEmpty) 'First Assessment Complete',
    if (data.totalExercises >= 10) '10 Exercises Done',
    if (streak(data, now, longest: true) >= 30) '30-Day Streak',
    if (data.cycles.any((c) => c.phaseLevel > 1)) 'Phase Upgraded',
  };
}
