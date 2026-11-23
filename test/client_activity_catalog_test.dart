import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows =
      (jsonDecode(
                File('assets/exercises/catalog.json').readAsStringSync(),
              )['activities']
              as List)
          .cast<Map<String, dynamic>>();
  test('All 40 questions have unique optional client activity entries', () {
    expect(rows.length, 40);
    expect(rows.map((r) => r['id']).toSet().length, 40);
    for (final domain in ['social', 'speech', 'cognitive', 'motor']) {
      expect(
        rows
            .where((r) => r['domain'] == domain)
            .map((r) => r['question'])
            .toSet(),
        {1, 2, 3, 4, 5, 6, 7, 8, 9, 10},
      );
    }
  });
  test('All packaged media references exist and share physical files', () {
    final assets = rows.map((r) => r['videoAsset']).whereType<String>().toSet();
    expect(assets.length, 18);
    for (final path in assets) {
      expect(File(path).existsSync(), true, reason: path);
    }
    Map<String, dynamic> item(String d, int q) =>
        rows.singleWhere((r) => r['domain'] == d && r['question'] == q);
    expect(item('social', 2)['videoAsset'], item('social', 5)['videoAsset']);
    expect(item('speech', 1)['videoAsset'], item('speech', 3)['videoAsset']);
    expect(
      item('cognitive', 3)['videoAsset'],
      item('cognitive', 4)['videoAsset'],
    );
  });
  test(
    'Motor is text only and professional assessment guidance is preserved',
    () {
      for (final row in rows.where((r) => r['domain'] == 'motor')) {
        expect(row['videoAsset'], null);
        expect(row['guidance'], contains('Precautions:'));
      }
      final speech = rows.singleWhere((r) => r['id'] == 'speech-q10');
      expect(speech['videoAsset'], null);
      expect(
        (speech['guidance'] as String).toLowerCase(),
        contains('professional'),
      );
      final motor = rows.singleWhere((r) => r['id'] == 'motor-q5');
      expect(
        (motor['guidance'] as String).toLowerCase(),
        contains('assessment'),
      );
    },
  );
}
