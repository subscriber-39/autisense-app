import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

/// Parent choices only; never an assessment, prescribed schedule or phase.
class ParentActivityPlan {
  ParentActivityPlan({
    required this.id,
    this.day = 1,
    this.complete = false,
    Map<int, List<String>>? choices,
    Set<int>? finished,
  }) : choices = choices ?? {},
       finished = finished ?? {};
  final String id;
  int day;
  bool complete;
  final Map<int, List<String>> choices;
  final Set<int> finished;
  Map<String, dynamic> toMap() => {
    'id': id,
    'day': day,
    'complete': complete,
    'choices': choices.map((k, v) => MapEntry('$k', v)),
    'finished': finished.toList(),
  };
  factory ParentActivityPlan.fromMap(Map<String, dynamic> m) {
    final day = m['day'] as int;
    if (day < 1 || day > 15) throw const FormatException('Invalid planner day');
    return ParentActivityPlan(
      id: m['id'],
      day: day,
      complete: m['complete'],
      choices: (m['choices'] as Map).map(
        (k, v) => MapEntry(int.parse(k), List<String>.from(v)),
      ),
      finished: Set<int>.from(m['finished']),
    );
  }
}

class ParentActivityPlanner {
  ParentActivityPlanner({Future<Directory> Function()? directory})
    : directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() directory;
  static final Map<String, Future<void>> _writes = {};
  Future<File> file(String owner) async {
    if (owner.split('/').length != 2 ||
        owner.split('/').any((s) => s.isEmpty)) {
      throw ArgumentError('A parent and child are required');
    }
    return File(
      '${(await directory()).path}/planner-${sha256.convert(utf8.encode(owner))}.json',
    );
  }

  Future<List<ParentActivityPlan>> load(String owner) async {
    final f = await file(owner);
    await _writes[f.path];
    if (!await f.exists()) return [];
    final data = jsonDecode(await f.readAsString());
    return (data['cycles'] as List)
        .map((m) => ParentActivityPlan.fromMap(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> save(String owner, ParentActivityPlan plan) async {
    final f = await file(owner);
    final snapshot = plan.toMap();
    final previous = _writes[f.path] ?? Future<void>.value();
    final next = previous.catchError((Object _) {}).then((_) async {
      final cycles = await f.exists()
          ? (jsonDecode(await f.readAsString())['cycles'] as List)
          : <dynamic>[];
      final i = cycles.indexWhere((m) => m['id'] == plan.id);
      if (i < 0) {
        cycles.add(snapshot);
      } else {
        cycles[i] = snapshot;
      }
      await f.parent.create(recursive: true);
      final temp = File('${f.path}.tmp');
      await temp.writeAsString(
        jsonEncode({'schema': 1, 'cycles': cycles}),
        flush: true,
      );
      await temp.rename(f.path);
    });
    _writes[f.path] = next;
    try {
      await next;
    } finally {
      if (identical(_writes[f.path], next)) _writes.remove(f.path);
    }
  }

  String activityOwner(String owner, ParentActivityPlan plan, int day) =>
      '$owner/planner/${plan.id}/$day';
  Future<Map<String, dynamic>?> participation(
    String owner,
    String activity,
  ) async {
    final root = await directory();
    final key = sha256.convert(utf8.encode('$owner/$activity'));
    final f = File('${root.path}/activity-$key.json');
    return await f.exists()
        ? Map<String, dynamic>.from(jsonDecode(await f.readAsString()))
        : null;
  }
}
