import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/screening_questions.dart';
import '../../models/screening_session.dart';
import 'routine_time_authority.dart';

String routineDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
DateTime civilRoutineDate(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

enum RoutineBaselinePolicy { first, latest }

/// Versioned, non-clinical topic matching. No model/assessment dependency.
abstract final class ActivityTopicMatching {
  static const version = 'answer-linked-support-v1';
  static const referralOnly = {'speech_10', 'motor_05'};
  static bool eligible(ScreeningSession s, String owner) {
    if ('${s.parentId}/${s.childId}' != owner ||
        !s.isComplete ||
        s.completedAt == null ||
        s.questionnaireVersion != ScreeningQuestions.version ||
        s.answers.length != 40) {
      return false;
    }
    final answers = {for (final a in s.answers) a.questionNumber: a};
    return answers.length == 40 &&
        ScreeningQuestions.all.every((q) {
          final a = answers[q.number];
          return a != null && a.domain == q.domain && a.questionText == q.text;
        });
  }

  static ScreeningSession? baseline(
    Iterable<ScreeningSession> sessions,
    String owner, {
    RoutineBaselinePolicy policy = RoutineBaselinePolicy.latest,
  }) {
    final all = sessions.where((s) => eligible(s, owner)).toList()
      ..sort((a, b) {
        final c = a.completedAt!.compareTo(b.completedAt!);
        return c != 0 ? c : a.sessionId.compareTo(b.sessionId);
      });
    return all.isEmpty
        ? null
        : policy == RoutineBaselinePolicy.first
        ? all.first
        : all.last;
  }

  static Map<String, dynamic> snapshot(
    ScreeningSession s,
    List<Map<String, dynamic>> catalog,
    DateTime now, {
    required String owner,
    required String id,
  }) {
    if (!eligible(s, owner)) {
      throw StateError(
        'A complete current-version screening for this child is required.',
      );
    }
    final byNumber = {for (final a in s.answers) a.questionNumber: a};
    final baseline = <Map<String, dynamic>>[];
    final selected = <String>[];
    final observations = <String>[];
    for (final q in ScreeningQuestions.all) {
      final answer = byNumber[q.number]!;
      baseline.add({
        'id': q.id,
        'number': q.number,
        'domain': q.domain.name,
        'text': q.text,
        'response': answer.response,
        'concernResponse': q.riskResponse,
      });
      if (answer.response != q.riskResponse) continue;
      if (referralOnly.contains(q.id)) {
        observations.add(q.id);
        continue;
      }
      final activity = '${q.domain.name}-q${(q.number - 1) % 10 + 1}';
      if (catalog.where((a) => a['id'] == activity).length != 1) {
        throw StateError('Activity mapping is unavailable.');
      }
      selected.add(activity);
    }
    if (selected.isEmpty) {
      throw StateError(
        observations.isEmpty
            ? 'No question-linked supportive activities were identified. The Activity Library remains available for optional browsing.'
            : 'The identified topics need observation and professional assessment, rather than an exercise routine. Please use Referral options.',
      );
    }
    final days = List.generate(
      15,
      (i) => {
        'day': i + 1,
        'date': routineDate(civilRoutineDate(now).add(Duration(days: i))),
        'activities': selected.length <= 15
            ? [selected[i % selected.length]]
            : [for (var j = i; j < selected.length; j += 15) selected[j]],
      },
    );
    return {
      'schema': 1,
      'id': id,
      'parentId': s.parentId,
      'childId': s.childId,
      'matchingVersion': version,
      'questionnaireVersion': s.questionnaireVersion,
      'baselineSessionId': s.sessionId,
      'baselineCompletedAt': s.completedAt!.toUtc().toIso8601String(),
      'createdAt': now.toUtc().toIso8601String(),
      'startDate': routineDate(now),
      'baseline': baseline,
      'activityIds': selected,
      'observationQuestionIds': observations,
      'days': days,
    };
  }
}

dynamic _freezeRoutine(dynamic v) {
  if (v is Map) {
    return Map<String, dynamic>.unmodifiable(
      v.map((k, value) => MapEntry(k as String, _freezeRoutine(value))),
    );
  }
  if (v is List) return List<dynamic>.unmodifiable(v.map(_freezeRoutine));
  return v;
}

class PersonalizedRoutine {
  PersonalizedRoutine._(
    this.snapshot,
    this.receipts,
    this.finished,
    this.followUp,
  );
  factory PersonalizedRoutine.fromMap(Map<String, dynamic> m) {
    final snap = Map<String, dynamic>.from(m['snapshot']);
    final hash = sha256.convert(utf8.encode(jsonEncode(snap))).toString();
    if (hash != m['snapshotHash'] ||
        snap['schema'] != 1 ||
        (snap['days'] as List).length != 15 ||
        (snap['baseline'] as List).length != 40) {
      throw const FormatException('Routine snapshot is invalid');
    }
    return PersonalizedRoutine._(
      _freezeRoutine(snap),
      _freezeRoutine(m['receipts'] ?? <String, dynamic>{}),
      _freezeRoutine(m['finished'] ?? <String, dynamic>{}),
      m['followUp'] == null ? null : _freezeRoutine(m['followUp']),
    );
  }
  final Map<String, dynamic> snapshot, receipts, finished;
  final Map<String, dynamic>? followUp;
  String get id => snapshot['id'];
  String get owner => '${snapshot['parentId']}/${snapshot['childId']}';
  String? get verifiedKey => snapshot['timingKey'] as String?;
  String get timingKey =>
      verifiedKey ??
      'l_${sha256.convert(utf8.encode(jsonEncode([owner, restrictedLegacyAssessmentSessionId])))}';
  bool dayServerVerified(int day) =>
      finished['$day']?['timeSource'] == 'firestore';
  List<String> activities(int day) =>
      List<String>.from(snapshot['days'][day - 1]['activities']);
  String date(int day) => snapshot['days'][day - 1]['date'];
  int get completedActivities => receipts.values
      .where((r) => r['status'] == 'Participated' && r['completedAt'] != null)
      .length;
  bool get complete =>
      List.generate(15, (i) => '${i + 1}').every(finished.containsKey);

  static String? assessmentBaselineId(String sessionId) {
    final parts = sessionId.split('~');
    if (parts.length != 4 || parts.first != 'postcycle') return null;
    try {
      return utf8.decode(base64Url.decode(parts.last));
    } on FormatException {
      return null;
    }
  }

  static bool isAssessmentSessionId(String sessionId) =>
      sessionId.startsWith('postcycle~') ||
      sessionId.startsWith('cycleassessment-');

  String get restrictedLegacyAssessmentSessionId {
    final baseline = base64Url.encode(
      utf8.encode(snapshot['baselineSessionId'] as String),
    );
    final created = DateTime.parse(snapshot['createdAt'] as String)
        .microsecondsSinceEpoch;
    return 'postcycle~$id~$created~$baseline';
  }

  String get assessmentSessionId {
    if (verifiedKey case final key?) return 'postcycle~$key~1~v1';
    // Fully completed routines created before trusted timing have no server
    // grant. Use the normal owned-screening namespace rather than reserving a
    // postcycle ID that Firestore must correctly reject without that grant.
    final identity = jsonEncode([
      owner,
      id,
      snapshot['createdAt'],
      snapshot['baselineSessionId'],
    ]);
    return 'cycleassessment-${sha256.convert(utf8.encode(identity))}';
  }

  Set<String> get assessmentSessionIds => {
    assessmentSessionId,
    if (verifiedKey == null) restrictedLegacyAssessmentSessionId,
  };

  bool assessmentEligible(DateTime now) =>
      complete &&
      (verifiedKey == null ||
          List.generate(15, (i) => i + 1).every(dayServerVerified));
  int get currentDay {
    for (var d = 1; d <= 15; d++) {
      if (!finished.containsKey('$d')) return d;
    }
    return 15;
  }

  List<Map<String, dynamic>> get questions => [
    for (final q in snapshot['baseline'])
      if ((snapshot['activityIds'] as List).contains(
        '${q['domain']}-q${(q['number'] - 1) % 10 + 1}',
      ))
        Map<String, dynamic>.from(q),
  ];
  Map<String, dynamic>? record(int day, String activity) =>
      receipts['$day/$activity'] == null
      ? null
      : Map<String, dynamic>.from(receipts['$day/$activity']);
  bool available(int day, DateTime now) =>
      routineDate(now).compareTo(date(day)) >= 0 &&
      (day == 1 || finished.containsKey('${day - 1}'));
  bool canFinish(int day, DateTime now) =>
      available(day, now) && responsesReady(day);

  bool responsesReady(int day) =>
      (day == 1 || finished.containsKey('${day - 1}')) &&
      !finished.containsKey('$day') &&
      activities(day).every(
        (id) => [
          'Participated',
          'Declined',
          'Stopped early',
          'Skipped',
        ].contains(record(day, id)?['status']),
      );
  bool get hasRemainingConcerns =>
      followUp != null &&
      questions.any(
        (q) => followUp!['answers'][q['id']] == q['concernResponse'],
      );
  Map<String, dynamic> toMap() => {
    'snapshot': snapshot,
    'snapshotHash': sha256
        .convert(utf8.encode(jsonEncode(snapshot)))
        .toString(),
    'receipts': receipts,
    'finished': finished,
    'followUp': followUp,
  };
}

/// Serialized atomic private storage; legacy Build 11 files are never migrated.
class PersonalizedRoutineStore {
  PersonalizedRoutineStore({
    Future<Directory> Function()? directory,
    this.timeAuthority,
  }) : directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() directory;
  final RoutineTimeAuthority? timeAuthority;
  static final revision = ValueNotifier<int>(0);
  static final Map<String, Future<void>> _queues = {};
  Future<File> file(String owner) async {
    if (owner.split('/').length != 2 ||
        owner.split('/').any((v) => v.isEmpty)) {
      throw ArgumentError('Parent and child required');
    }
    return File(
      '${(await directory()).path}/personalized-${sha256.convert(utf8.encode(owner))}.json',
    );
  }

  Future<void> removeDeletedChild(
    String owner,
    bool Function() authorized,
  ) async {
    final f = await file(owner);
    final key = sha256.convert(utf8.encode(owner));
    final marker = File('${f.parent.path}/child-deleted-$key.json');
    if (!authorized()) throw StateError('Owner changed');
    marker.writeAsStringSync('{"deleted":true}', flush: true);
    try {
      await _queues[f.path];
    } catch (_) {
      /* pending deletion rejects writes */
    }
    if (!authorized()) throw StateError('Owner changed');
    for (final target in [f, File('${f.path}.tmp')]) {
      if (target.existsSync()) target.deleteSync();
    }
    revision.value++;
  }

  bool _blocked(File f, String owner) {
    final key = sha256.convert(utf8.encode(owner));
    return File('${f.parent.path}/child-deleted-$key.json').existsSync() ||
        File('${f.parent.path}/delete-cleanup-$key.json').existsSync();
  }

  Future<List<PersonalizedRoutine>> _read(File f, String owner) async {
    if (!await f.exists()) return [];
    final m = jsonDecode(await f.readAsString());
    if (m['schema'] != 1) {
      throw const FormatException('Unsupported routine file');
    }
    final all = (m['cycles'] as List)
        .map((r) => PersonalizedRoutine.fromMap(Map<String, dynamic>.from(r)))
        .toList();
    if (all.any((r) => r.owner != owner)) {
      throw const FormatException('Routine owner mismatch');
    }
    return all;
  }

  Future<List<PersonalizedRoutine>> load(String owner) async {
    final f = await file(owner);
    await _queues[f.path];
    return _read(f, owner);
  }

  Future<T> _transaction<T>(
    String owner,
    Future<T> Function(List<PersonalizedRoutine>) action,
  ) async {
    final f = await file(owner);
    final previous = _queues[f.path] ?? Future<void>.value();
    late T result;
    final next = previous.catchError((Object _) {}).then((_) async {
      if (_blocked(f, owner)) {
        throw StateError('Child deletion is pending or complete.');
      }
      final all = await _read(f, owner);
      result = await action(all);
      await f.parent.create(recursive: true);
      final temp = File('${f.path}.tmp');
      await temp.writeAsString(
        jsonEncode({'schema': 1, 'cycles': all.map((r) => r.toMap()).toList()}),
        flush: true,
      );
      if (_blocked(f, owner)) {
        if (temp.existsSync()) temp.deleteSync();
        throw StateError('Child deletion is pending or complete.');
      }
      temp.renameSync(f.path);
    });
    _queues[f.path] = next;
    try {
      await next;
      revision.value++;
      return result;
    } finally {
      if (identical(_queues[f.path], next)) _queues.remove(f.path);
    }
  }

  Future<PersonalizedRoutine> start(
    String owner,
    ScreeningSession baseline,
    List<Map<String, dynamic>> catalog,
    DateTime now,
  ) => _transaction(owner, (all) async {
    final active = all.where((r) => !r.complete).lastOrNull;
    if (active != null) return active;
    if (all.length >= 4) {
      throw StateError(
        'Four supportive routines are already saved. Please review persistent concerns with a qualified professional.',
      );
    }
    if (all case [..., final previous]) {
      if (!previous.assessmentSessionIds.contains(baseline.sessionId) ||
          !ActivityTopicMatching.eligible(baseline, owner)) {
        throw StateError(
          'Complete and save the full 40-question assessment for the previous routine before starting another routine.',
        );
      }
    }
    final id = 'routine-${all.length + 1}';
    final authority = timeAuthority;
    final key =
        'v_${sha256.convert(utf8.encode(jsonEncode([owner, id, baseline.sessionId])))}';
    final anchor = authority == null
        ? null
        : await authority.anchor(
            owner,
            key,
            1,
            binding: (cycleId: id, baselineSessionId: baseline.sessionId),
          );
    final snap = ActivityTopicMatching.snapshot(
      baseline,
      catalog,
      anchor?.startCivilDate ?? now,
      owner: owner,
      id: id,
    );
    if (anchor != null) {
      snap['createdAt'] = anchor.at.toIso8601String();
      snap['timingKey'] = key;
    }
    final r = PersonalizedRoutine.fromMap({
      'snapshot': snap,
      'snapshotHash': sha256.convert(utf8.encode(jsonEncode(snap))).toString(),
    });
    all.add(r);
    return r;
  });
  Future<PersonalizedRoutine> _update(
    String owner,
    String id,
    FutureOr<void> Function(Map<String, dynamic>, PersonalizedRoutine) action,
  ) => _transaction(owner, (all) async {
    final i = all.indexWhere((r) => r.id == id);
    if (i < 0) throw StateError('Routine not found');
    final before = all[i];
    final m = Map<String, dynamic>.from(jsonDecode(jsonEncode(before.toMap())));
    await action(m, before);
    final next = PersonalizedRoutine.fromMap(m);
    all[i] = next;
    return next;
  });
  Future<PersonalizedRoutine> record(
    String owner,
    String id,
    int day,
    String activity, {
    required String status,
    required String comfort,
    required String notes,
    required DateTime now,
  }) => _update(owner, id, (m, r) {
    if (day < 1 ||
        day > 15 ||
        !(timeAuthority != null
            ? day == 1 || r.finished.containsKey('${day - 1}')
            : r.available(day, now)) ||
        r.finished.containsKey('$day') ||
        !r.activities(day).contains(activity) ||
        ![
          'Offered',
          'Participated',
          'Declined',
          'Stopped early',
          'Skipped',
        ].contains(status) ||
        !['Comfortable', 'Uncertain', 'Distressed'].contains(comfort) ||
        notes.length > 2000) {
      throw StateError('Participation cannot be saved for this day.');
    }
    final old = r.record(day, activity);
    final time = now.toUtc().toIso8601String();
    m['receipts']['$day/$activity'] = {
      'parentId': r.snapshot['parentId'],
      'childId': r.snapshot['childId'],
      'cycleId': id,
      'day': day,
      'activityId': activity,
      'status': status,
      'comfort': comfort,
      'notes': notes,
      'recordedAt': time,
      'completedAt': status == 'Participated'
          ? (old?['completedAt'] ?? time)
          : null,
    };
  });
  Future<PersonalizedRoutine> finish(
    String owner,
    String id,
    int day,
    DateTime now,
  ) => _update(owner, id, (m, r) async {
    if (r.finished.containsKey('$day')) return;
    final authority = timeAuthority;
    if (day < 1 ||
        day > 15 ||
        !r.responsesReady(day) ||
        (authority == null && !r.available(day, now))) {
      throw StateError(
        'Record participation or a skip for every assigned activity first.',
      );
    }
    if (r.verifiedKey != null && authority == null) {
      throw StateError(routineOnlineMessage);
    }
    var finishedAt = now.toUtc();
    if (authority != null) {
      final anchor = await authority.anchor(
        owner,
        r.timingKey,
        r.verifiedKey == null ? r.currentDay : 1,
        binding: r.verifiedKey == null
            ? null
            : (
                cycleId: r.id,
                baselineSessionId: r.snapshot['baselineSessionId'] as String,
              ),
      );
      // A legacy cycle may already contain locally finalized predecessors while
      // its server anchor survived an interrupted migration without their day
      // receipts. Recreate only those immutable predecessors, in order. Server
      // date and ownership rules still authorize every receipt independently.
      if (r.verifiedKey == null && anchor.firstDay < day) {
        for (var previous = anchor.firstDay; previous < day; previous++) {
          if (!r.finished.containsKey('$previous')) {
            throw RoutineIneligibleFailure(
              day,
              r.date(day),
              previousDay: previous,
            );
          }
          await authority.finalize(
            owner,
            r.timingKey,
            previous,
            anchor.civilOpening(r.date(previous)),
          );
        }
      }
      finishedAt = await authority.finalize(
        owner,
        r.timingKey,
        day,
        anchor.civilOpening(r.date(day)),
      );
    }
    m['finished']['$day'] = {
      'status':
          r
              .activities(day)
              .every((a) => r.record(day, a)?['status'] == 'Participated')
          ? 'completed'
          : 'with_skips',
      'finishedAt': finishedAt.toIso8601String(),
      if (authority != null) 'timeSource': 'firestore',
    };
  });
  Future<PersonalizedRoutine> followUp(
    String owner,
    String id,
    Map<String, bool> answers,
    String observations,
    DateTime now,
  ) => _update(owner, id, (m, r) {
    if (!r.complete ||
        routineDate(now).compareTo(r.date(15)) < 0 ||
        observations.length > 2000 ||
        answers.length != r.questions.length ||
        r.questions.any((q) => !answers.containsKey(q['id']))) {
      throw StateError(
        'Finish the routine and answer every follow-up question.',
      );
    }
    if (r.followUp != null) return;
    m['followUp'] = {
      'version': 'focused-response-comparison-v1',
      'parentId': r.snapshot['parentId'],
      'childId': r.snapshot['childId'],
      'cycleId': id,
      'baselineSessionId': r.snapshot['baselineSessionId'],
      'answers': answers,
      'observations': observations,
      'completedAt': now.toUtc().toIso8601String(),
    };
  });
}
