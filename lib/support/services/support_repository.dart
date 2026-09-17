import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/support_models.dart';
import 'exercise_content_service.dart';

abstract interface class SupportRepository {
  Future<SupportSnapshot> load(String parentId, String childId);
  Future<InterventionCycle> start(
    String parentId,
    String childId,
    String zoneId,
    InterventionCycle? previous,
  );
  Future<void> complete(
    InterventionCycle cycle,
    int day,
    String exerciseId,
    DateTime now,
  );
  Future<void> assess(InterventionCycle cycle, BehavioralAssessment assessment);
  Future<void> preferences(
    String parentId,
    String childId,
    NotificationPreferences preferences,
  );
}

class UnavailableSupportRepository implements SupportRepository {
  @override
  Future<SupportSnapshot> load(String p, String c) async =>
      const SupportSnapshot();
  @override
  Future<InterventionCycle> start(
    String p,
    String c,
    String z,
    InterventionCycle? previous,
  ) async => throw StateError('Support services unavailable.');
  @override
  Future<void> complete(
    InterventionCycle c,
    int d,
    String e,
    DateTime n,
  ) async => throw StateError('Support services unavailable.');
  @override
  Future<void> assess(InterventionCycle c, BehavioralAssessment a) async =>
      throw StateError('Support services unavailable.');
  @override
  Future<void> preferences(
    String p,
    String c,
    NotificationPreferences n,
  ) async => throw StateError('Support services unavailable.');
}

class FirebaseSupportRepository implements SupportRepository {
  FirebaseSupportRepository(
    this.db, {
    this.development = supportDevelopmentEnabled,
  });
  final FirebaseFirestore db;
  final bool development;
  DocumentReference<Map<String, dynamic>> child(String p, String c) =>
      db.collection('parents').doc(p).collection('children').doc(c);
  DocumentReference<Map<String, dynamic>> cycleRef(InterventionCycle c) =>
      child(c.parentId, c.childId).collection('exercise_cycles').doc(c.cycleId);
  @override
  Future<SupportSnapshot> load(String p, String c) async {
    final ref = child(p, c);
    final results = await Future.wait([
      ref.collection('exercise_cycles').get(),
      ref.collection('assessments').get(),
    ]);
    final cycles =
        results[0].docs.map((d) => InterventionCycle.fromMap(d.data())).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final assessments =
        results[1].docs
            .map((d) => BehavioralAssessment.fromMap(d.data()))
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final days = <String, Map<int, ExerciseDay>>{};
    var cached = results.any((r) => r.metadata.isFromCache);
    await Future.wait(
      cycles.map((cycle) async {
        final snapshot = await cycleRef(cycle).collection('days').get();
        cached = cached || snapshot.metadata.isFromCache;
        days[cycle.cycleId] = {
          for (final d in snapshot.docs)
            int.parse(d.id): ExerciseDay.fromMap(d.data()),
        };
      }),
    );
    final prefs = await ref
        .collection('notification_preferences')
        .doc('current')
        .get();
    return SupportSnapshot(
      cycles: cycles,
      days: days,
      assessments: assessments,
      preferences: prefs.exists
          ? NotificationPreferences.fromMap(prefs.data()!)
          : const NotificationPreferences(),
      fromCache: cached || prefs.metadata.isFromCache,
    );
  }

  @override
  Future<InterventionCycle> start(
    String p,
    String c,
    String zoneId,
    InterventionCycle? previous,
  ) async {
    final ref = child(p, c);
    final ExerciseContentService content = development
        ? const DevelopmentExerciseContentService()
        : FirestoreExerciseContentService(ref);
    final schedule = await content.schedule(previous?.phaseLevel ?? 1);
    // Deterministic chain IDs make retries/restarts idempotent, even after a timeout.
    final id = previous == null
        ? 'cycle-1'
        : 'cycle-${int.parse(previous.cycleId.split('-').last) + 1}';
    final cycle = InterventionCycle(
      cycleId: id,
      childId: c,
      parentId: p,
      startDate: civilDate(tz.TZDateTime.now(resolveZone(zoneId))),
      zoneId: zoneId,
      createdAt: DateTime.now(),
      schedule: schedule,
      phaseLevel: previous?.phaseLevel ?? 1,
      previousCycleId: previous?.cycleId,
      contentVersion: content.version,
    );
    final target = ref.collection('exercise_cycles').doc(id);
    return db.runTransaction((tx) async {
      final existing = await tx.get(target);
      if (existing.exists) return InterventionCycle.fromMap(existing.data()!);
      tx.set(target, {
        ...cycle.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return cycle;
    });
  }

  @override
  Future<void> complete(
    InterventionCycle cycle,
    int day,
    String exerciseId,
    DateTime now,
  ) async {
    final ref = cycleRef(cycle).collection('days').doc('$day');
    await db.runTransaction((tx) async {
      final current = await tx.get(ref);
      final previous = day == 1
          ? null
          : await tx.get(cycleRef(cycle).collection('days').doc('${day - 1}'));
      final previousDay = previous?.exists == true
          ? ExerciseDay.fromMap(previous!.data()!)
          : null;
      if (!cycle.unlocked(day, {day - 1: ?previousDay}, now) ||
          !cycle.schedule[day - 1].any((e) => e.id == exerciseId)) {
        throw StateError('This exercise is locked.');
      }
      final completions = current.exists
          ? ExerciseDay.fromMap(current.data()!).completions
          : <String, DateTime>{};
      if (completions.containsKey(exerciseId)) return;
      tx.set(ref, {
        'dayNumber': day,
        'completions': {
          for (final e in completions.entries)
            e.key: Timestamp.fromDate(e.value),
          exerciseId: FieldValue.serverTimestamp(),
        },
      });
    });
  }

  @override
  Future<void> assess(InterventionCycle c, BehavioralAssessment a) async {
    final ref = child(
      c.parentId,
      c.childId,
    ).collection('assessments').doc(a.cycleId);
    await db.runTransaction((tx) async {
      final existing = await tx.get(ref);
      if (!existing.exists) {
        tx.set(ref, {...a.toMap(), 'createdAt': FieldValue.serverTimestamp()});
      }
    });
  }

  @override
  Future<void> preferences(String p, String c, NotificationPreferences n) =>
      child(
        p,
        c,
      ).collection('notification_preferences').doc('current').set(n.toMap());
}
