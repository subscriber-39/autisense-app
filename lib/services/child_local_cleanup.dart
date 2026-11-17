import '../support/services/personalized_activity_routine.dart';

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../support/services/parent_activity_planner.dart';
import '../support/services/client_activity_catalog.dart';
import 'local_child_photos.dart';

/// Private retry journal survives uncertain network completion and process death.
/// Only invoked by AppState after the authenticated callable confirms deletion.
class ChildLocalCleanup {
  ChildLocalCleanup({Future<Directory> Function()? directory})
    : directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() directory;
  Future<File> journal(String owner, String child) async => File(
    '${(await directory()).path}/delete-cleanup-${sha256.convert(utf8.encode('$owner/$child'))}.json',
  );
  Future<void> remember(String owner, String child) async {
    final f = await journal(owner, child);
    await f.parent.create(recursive: true);
    final temp = File('${f.path}.tmp');
    await temp.writeAsString(
      jsonEncode({'owner': owner, 'child': child}),
      flush: true,
    );
    await temp.rename(f.path);
  }

  Future<List<String>> pending(String owner) async {
    final root = await directory();
    if (!await root.exists()) return [];
    final children = <String>[];
    await for (final f in root.list()) {
      if (f is File &&
          f.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('delete-cleanup-') &&
          f.path.endsWith('.json')) {
        final m = jsonDecode(await f.readAsString());
        if (m['owner'] == owner) children.add(m['child']);
      }
    }
    return children;
  }

  Future<void> clear(
    String owner,
    String child,
    LocalChildPhotos photos,
    bool Function() authorized,
  ) async {
    if (!authorized()) throw StateError('Owner changed');
    final root = await directory(),
        store = ParentActivityPlanner(directory: directory);
    final scope = '$owner/$child';
    final plans = await store.load(scope);
    final items = await ClientActivityCatalog.load();
    for (final item in items) {
      final owners = [
        scope,
        for (final p in plans)
          for (var d = 1; d <= 15; d++) store.activityOwner(scope, p, d),
      ];
      for (final o in owners) {
        final key = sha256.convert(utf8.encode('$o/${item['id']}'));
        for (final suffix in ['', '.tmp']) {
          if (!authorized()) throw StateError('Owner changed');
          final f = File('${root.path}/activity-$key.json$suffix');
          if (f.existsSync()) f.deleteSync();
        }
      }
    }
    await photos.save(owner, child, null);
    if (!authorized()) throw StateError('Owner changed');
    await PersonalizedRoutineStore(directory: directory)
        .removeDeletedChild(scope, authorized);
    final plan = await store.file(scope);
    for (final f in [plan, File('${plan.path}.tmp')]) {
      if (f.existsSync()) f.deleteSync();
    }
    final j = await journal(owner, child);
    if (!authorized()) throw StateError('Owner changed');
    if (j.existsSync()) j.deleteSync();
  }
}
