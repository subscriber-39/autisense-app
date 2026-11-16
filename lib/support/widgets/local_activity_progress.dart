import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/l10n/app_localizations.dart';

class LocalActivityProgress extends StatelessWidget {
  const LocalActivityProgress({super.key, required this.owner});
  final String owner;
  Future<List<String>> load() async {
    final dir = await getApplicationSupportDirectory();
    final catalog = jsonDecode(
      await rootBundle.loadString('assets/exercises/catalog.json'),
    );
    final rows = <String>[];
    for (final item in catalog['activities'] as List) {
      final key = sha256.convert(utf8.encode('$owner/${item['id']}'));
      final file = File('${dir.path}/activity-$key.json');
      if (await file.exists()) {
        final d = jsonDecode(await file.readAsString());
        rows.add('${item['title']}: ${d['participation']} · ${d['comfort']}');
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: load(),
    builder: (context, s) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppText('Activity participation'),
        const AppText(
          'Saved on this device only; records do not automatically sync between devices.',
        ),
        if (s.hasError)
          const AppText('Local participation records could not load.'),
        if (s.hasData && s.data!.isEmpty)
          const AppText('No participation recorded yet.'),
        for (final row in s.data ?? <String>[])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(row),
          ),
      ],
    ),
  );
}
