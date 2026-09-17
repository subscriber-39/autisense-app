import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/startup/startup_diagnostics.dart';

import '../models/support_models.dart';
import '../services/support_repository.dart';
import '../services/assessment_service.dart';
import '../services/reviewed_content_service.dart';

class SupportController extends ChangeNotifier {
  SupportController({
    required this.repository,
    required this.parentId,
    required this.childId,
    this.timeout = const Duration(seconds: 15),
  });
  final SupportRepository repository;
  final String parentId, childId;
  final Duration timeout;
  SupportSnapshot data = const SupportSnapshot();
  bool loading = false, busy = false, _disposed = false;
  String? error;
  AssessmentOutcomeClassifier policy = const AssessmentOutcomeClassifier();
  ReviewedContent content = const ReviewedContent();
  void emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    emit();
    try {
      final value = await timedStartup(
        'Support records (after Home)',
        () => repository.load(parentId, childId).timeout(timeout),
      );
      final configured = await timedStartup(
        'Assessment config (after Home)',
        () => AssessmentOutcomeClassifier.load().timeout(timeout),
      );
      final reviewed = await timedStartup(
        'Reviewed content (after Home)',
        () => ReviewedContent.load().timeout(timeout),
      );
      if (!_disposed) {
        data = value;
        policy = configured;
        content = reviewed;
      }
    } catch (_) {
      if (!_disposed) error = 'Support records could not be loaded. Check your connection and retry.';
    } finally {
      loading = false;
      emit();
    }
  }

  Future<void> action(Future<void> Function() operation) async {
    if (busy || _disposed) return;
    busy = true;
    error = null;
    emit();
    try {
      await operation().timeout(timeout);
      if (!_disposed) await load();
    } catch (failure) {
      if (!_disposed) {
        error =
            failure is StateError &&
                const [
                  'Exercise content is not installed.',
                  'Exercise content is awaiting review.',
                  'Exercise content configuration is invalid.',
                ].contains(failure.message)
            ? failure.message
            : 'The change was not confirmed. Reconnect and retry; duplicate saves are safe.';
      }
    } finally {
      busy = false;
      emit();
    }
  }

  Future<void> complete(int day, String id, DateTime now) async {
    final cycle = data.latest;
    if (cycle == null ||
        busy ||
        !cycle.unlocked(day, data.days[cycle.cycleId] ?? {}, now)) {
      return;
    }
    final old = data;
    final days = {...data.days}, byDay = {...?days[cycle.cycleId]};
    final completions = {...?byDay[day]?.completions};
    if (completions.containsKey(id)) return;
    completions[id] = now;
    byDay[day] = ExerciseDay(dayNumber: day, completions: completions);
    days[cycle.cycleId] = byDay;
    data = SupportSnapshot(
      cycles: data.cycles,
      days: days,
      assessments: data.assessments,
      preferences: data.preferences,
      fromCache: data.fromCache,
    );
    await action(() => repository.complete(cycle, day, id, now));
    if (error != null && !_disposed) {
      data = old;
      emit();
    }
  }

  AssessmentComparison? get comparison {
    final latest = data.assessments.lastOrNull;
    if (latest == null) return null;
    final prior = data.assessments
        .where(
          (a) => a.version == latest.version && a.cycleId != latest.cycleId,
        )
        .lastOrNull;
    return AssessmentComparison(prior, latest);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
