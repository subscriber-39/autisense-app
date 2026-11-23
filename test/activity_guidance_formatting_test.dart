import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autism_care_app/data/screening_questions.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/support/models/activity_guidance.dart';
import 'package:autism_care_app/support/widgets/activity_guidance_view.dart';
import 'package:autism_care_app/support/screens/client_activity_library.dart';

import 'phase_five_test.dart' show host;

void main() {
  final rows =
      (jsonDecode(
                File('assets/exercises/catalog.json').readAsStringSync(),
              )['activities']
              as List)
          .cast<Map<String, dynamic>>();
  test('All 40 retain full questions and exclude concern/risk terminology without mutating source', () {
    final before = jsonEncode(rows);
    for (final row in rows) {
      final g = ActivityGuidance.fromActivity(row);
      final question = g.sections
          .singleWhere((s) => s.heading == 'Question')
          .lines
          .single;
      final raw = row['guidance'] as String?;
      final expected = raw == null
          ? ScreeningQuestions.content[ScreeningDomain.values.byName(
              row['domain'],
            )]![row['question'] - 1]
          : RegExp(
              r'^Question: (.*)$',
              multiLine: true,
            ).firstMatch(raw)!.group(1)!;
      expect(question, expected, reason: row['id']);
      final text = [
        g.questionTitle,
        ...g.sections.expand((s) => [s.heading, ...s.lines]),
      ].join('\n').toLowerCase();
      for (final term in [
        'concern response',
        'risk point',
        'normally scored',
        'reverse-scored',
      ]) {
        expect(text, isNot(contains(term)), reason: row['id']);
      }
    }
    expect(jsonEncode(rows), before);
  });
  test('All 16 supplied instruction and precaution paragraphs remain complete and ordered', () {
    final docs = rows.where((r) => r['guidance'] != null).toList();
    expect(docs.length, 16);
    for (final row in docs) {
      final raw = row['guidance'] as String;
      final g = ActivityGuidance.fromActivity(row);
      List<String> lines(String text) => text
          .split('\n')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final instructions = raw
          .split('Parent instructions:')[1]
          .split('Suggested duration:')[0];
      expect(
        g.sections.singleWhere((s) => s.heading == 'Parent Instructions').lines,
        lines(instructions),
        reason: row['id'],
      );
      expect(
        g.sections.singleWhere((s) => s.heading == 'Precautions').lines,
        lines(raw.split('Precautions:')[1]),
        reason: row['id'],
      );
      expect(
        g.sections.map((s) => s.heading).toSet(),
        ActivityGuidance.headings.values.toSet(),
      );
    }
  });
  testWidgets(
    'Motor Q2 headings bold; full question, numbered instructions and precautions visible',
    (tester) async {
      final row = rows.singleWhere((r) => r['id'] == 'motor-q2');
      final g = ActivityGuidance.fromActivity(row);
      await tester.pumpWidget(
        host(SingleChildScrollView(child: ActivityGuidanceView(guidance: g))),
      );
      for (final label in [
        g.questionTitle,
        ...g.sections.map((s) => '${s.heading}:'),
      ]) {
        expect(
          tester.widget<Text>(find.text(label)).style!.fontWeight,
          FontWeight.bold,
        );
      }
      expect(
        find.text(
          'Does your child walk without noticeable difficulty for their age?',
        ),
        findsOneWidget,
      );
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('•'), findsWidgets);
      expect(find.textContaining('seek pediatric assessment'), findsOneWidget);
      expect(find.textContaining('Concern response'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Speech Q9 subheadings are bold while their original text is retained',
    (tester) async {
      final row = rows.singleWhere((r) => r['id'] == 'speech-q9');
      await tester.pumpWidget(
        host(
          SingleChildScrollView(
            child: ActivityGuidanceView(
              guidance: ActivityGuidance.fromActivity(row),
            ),
          ),
        ),
      );
      for (final label in [
        'Try sound turns:',
        'Try block turns:',
        'Accept any response:',
      ]) {
        final text = tester.widget<Text>(
          find.byWidgetPredicate(
            (w) =>
                w is Text &&
                w.textSpan != null &&
                w.textSpan!.toPlainText().startsWith(label),
          ),
        );
        final span = text.textSpan! as TextSpan;
        expect(
          (span.children!.first as TextSpan).style!.fontWeight,
          FontWeight.bold,
        );
      }
    },
  );
  for (final domain in ['social', 'speech', 'cognitive', 'motor']) {
    testWidgets(
      'Library title bold with capitalized secondary domain: $domain',
      (tester) async {
        final row = rows.firstWhere((r) => r['domain'] == domain);
        await tester.pumpWidget(
          host(ClientActivityLibrary(catalogLoader: () async => [row])),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.text(row['title'])).style!.fontWeight,
          FontWeight.bold,
        );
        expect(
          find.text('${activityDomainLabel(domain)} • Q${row['question']}'),
          findsOneWidget,
        );
      },
    );
  }
}
