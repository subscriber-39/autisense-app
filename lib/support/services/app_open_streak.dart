import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'personalized_activity_routine.dart' show routineDate, civilRoutineDate;

class AppOpenStreakStore {
  AppOpenStreakStore({Future<Directory> Function()? directory})
    : directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() directory;
  static final Map<String, Future<void>> _writes = {};
  Future<File> _file(String parent) async {
    if (parent.isEmpty) throw ArgumentError('Signed-in profile required');
    final root = await directory();
    return File(
      '${root.path}/app-open-${sha256.convert(utf8.encode(parent))}.json',
    );
  }

  Future<int> read(String parent) async {
    final file = await _file(parent);
    await _writes[file.path];
    if (!await file.exists()) return 0;
    final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return data['count'] as int;
  }

  Future<int> record(String parent, DateTime localNow) async {
    final f = await _file(parent);
    final previous = _writes[f.path] ?? Future<void>.value();
    var result = 0;
    final next = previous.catchError((Object _) {}).then((_) async {
      final old = await f.exists()
          ? Map<String, dynamic>.from(jsonDecode(await f.readAsString()))
          : <String, dynamic>{};
      final updated = advance(old, localNow);
      result = updated['count'];
      await f.parent.create(recursive: true);
      final temp = File('${f.path}.tmp');
      await temp.writeAsString(jsonEncode(updated), flush: true);
      await temp.rename(f.path);
    });
    _writes[f.path] = next;
    try {
      await next;
      return result;
    } finally {
      if (identical(_writes[f.path], next)) _writes.remove(f.path);
    }
  }

  /// Local civil dates, with monotonic UTC/date high-water marks. DST hours do not
  /// affect consecutive calendar dates. Backward clock/travel never earns a day.
  static Map<String, dynamic> advance(Map<String, dynamic> old, DateTime now) {
    final day = routineDate(now), utc = now.toUtc();
    if (old.isEmpty) {
      return {
        'lastDay': day,
        'lastUtc': utc.toIso8601String(),
        'count': 1,
        'offsetMinutes': now.timeZoneOffset.inMinutes,
      };
    }
    final last = DateTime.parse(old['lastDay']);
    final difference = civilRoutineDate(now)
        .difference(DateTime.utc(last.year, last.month, last.day))
        .inDays;
    if (difference <= 0 || utc.isBefore(DateTime.parse(old['lastUtc']))) {
      return Map.from(old);
    }
    return {
      'lastDay': day,
      'lastUtc': utc.toIso8601String(),
      'count': difference == 1 ? (old['count'] as int) + 1 : 1,
      'offsetMinutes': now.timeZoneOffset.inMinutes,
    };
  }
}
