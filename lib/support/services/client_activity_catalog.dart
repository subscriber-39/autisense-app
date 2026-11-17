import 'dart:convert';

import 'package:flutter/services.dart';

/// One offline registry shared by Daily Exercises and the Activity Library.
/// Activity availability does not declare a reviewed 15-day schedule.
abstract final class ClientActivityCatalog {
  static Future<List<Map<String, dynamic>>> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    final content = await assets
        .loadString('assets/exercises/catalog.json')
        .timeout(const Duration(seconds: 10));
    final rows = parse(jsonDecode(content));
    final installed = (await AssetManifest.loadFromAssetBundle(
      assets,
    ).timeout(const Duration(seconds: 10))).listAssets().toSet();
    if (rows.any(
      (row) =>
          row['videoAsset'] != null && !installed.contains(row['videoAsset']),
    )) {
      throw const FormatException('Activity media asset missing');
    }
    return rows;
  }

  static List<Map<String, dynamic>> parse(dynamic data) {
    if (data is! Map || data['activities'] is! List) {
      throw const FormatException('Invalid activity catalog');
    }
    final rows = (data['activities'] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    if (rows.length != 40 || rows.map((r) => r['id']).toSet().length != 40) {
      throw const FormatException('Incomplete activity catalog');
    }
    for (final domain in ['social', 'speech', 'cognitive', 'motor']) {
      final domainRows = rows.where((r) => r['domain'] == domain).toList();
      if (domainRows.length != 10 ||
          !domainRows
              .map((r) => r['question'])
              .toSet()
              .containsAll(List.generate(10, (i) => i + 1))) {
        throw const FormatException('Invalid activity mapping');
      }
    }
    for (final row in rows) {
      final video = row['videoAsset'];
      if (row['title'] is! String ||
          (row['title'] as String).trim().isEmpty ||
          row['id'] != '${row['domain']}-q${row['question']}' ||
          (video != null &&
              (video is! String ||
                  !RegExp(r'^assets/exercises/videos/[a-z]+-[0-9]+\.mp4$')
                      .hasMatch(video))) ||
          (row['domain'] == 'motor' &&
              (video != null || row['guidance'] is! String))) {
        throw const FormatException('Invalid activity entry');
      }
    }
    return List.unmodifiable(rows);
  }
}
