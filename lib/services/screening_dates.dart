import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../data/legacy_screening_questions.dart';
import '../data/screening_questions.dart';
import '../models/screening_session.dart';

abstract final class ScreeningDates {
  static DateTime? completion(ScreeningSession session, {DateTime? now}) {
    final date = session.completedAt;
    if (!session.isComplete ||
        date == null ||
        date.isBefore(session.startedAt) ||
        date.isAfter(now ?? DateTime.now())) {
      return null;
    }
    return date;
  }

  static DateTime? latest(
    Iterable<ScreeningSession> sessions, {
    required String parentId,
    required String childId,
    required DateTime now,
  }) {
    DateTime? latest;
    for (final session in sessions) {
      if (session.parentId != parentId || session.childId != childId) continue;
      final date = completion(session, now: now);
      if (date == null || (latest != null && !date.isAfter(latest))) continue;
      final questions = switch (session.questionnaireVersion) {
        ScreeningQuestions.version => ScreeningQuestions.all,
        LegacyScreeningQuestions.version => LegacyScreeningQuestions.all,
        _ => null,
      };
      if (questions == null || session.answers.length != questions.length) {
        continue;
      }
      final answers = {
        for (final answer in session.answers) answer.questionNumber: answer,
      };
      if (questions.every((q) {
        final answer = answers[q.number];
        return answer?.domain == q.domain && answer?.questionText == q.text;
      })) {
        latest = date;
      }
    }
    return latest;
  }

  static int compareNewest(ScreeningSession a, ScreeningSession b) {
    final first = completion(a);
    final second = completion(b);
    if (first == null) return second == null ? 0 : 1;
    return second == null ? -1 : second.compareTo(first);
  }

  static String display(
    ScreeningSession session, {
    String locale = 'en',
    String unavailable = 'Not recorded',
  }) {
    final date = session.isComplete ? completion(session) : session.startedAt;
    return date == null ? unavailable : format(date, locale: locale);
  }

  static int elapsedDays(DateTime completed, DateTime now) {
    DateTime civil(DateTime value) {
      final local = value.toLocal();
      return DateTime.utc(local.year, local.month, local.day);
    }

    return civil(now).difference(civil(completed)).inDays;
  }

  static String format(DateTime value, {String locale = 'en'}) {
    final date = value.toLocal();
    if (!locale.startsWith('en')) {
      // The local data initializer registers the symbols synchronously.
      unawaited(initializeDateFormatting(locale));
      return DateFormat('EEE d MMM yyyy', locale).format(date);
    }
    final suffix = switch (date.day % 100) {
      11 || 12 || 13 => 'th',
      _ => switch (date.day % 10) {
        1 => 'st',
        2 => 'nd',
        3 => 'rd',
        _ => 'th',
      },
    };
    return '${DateFormat('EEE d', 'en_US').format(date)}$suffix ${DateFormat('MMM yyyy', 'en_US').format(date)}';
  }
}
