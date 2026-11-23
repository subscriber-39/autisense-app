import '../../data/screening_questions.dart';
import '../../models/screening_question.dart';

class ActivityGuidanceSection {
  const ActivityGuidanceSection(this.heading, this.lines);
  final String heading;
  final List<String> lines;
  bool get numbered => heading == 'Parent Instructions';
  bool get bulleted => heading == 'Precautions';
}

/// Presentation adapter only: original catalog, questions and scoring are untouched.
class ActivityGuidance {
  const ActivityGuidance(this.questionTitle, this.sections);
  final String questionTitle;
  final List<ActivityGuidanceSection> sections;
  static const headings = {
    'question': 'Question',
    'recommended activity': 'Recommended Activity',
    'objective': 'Objective',
    'materials': 'Materials',
    'parent instructions': 'Parent Instructions',
    'suggested duration': 'Suggested Duration',
    'precautions': 'Precautions',
  };

  factory ActivityGuidance.fromActivity(Map<String, dynamic> item) {
    final domain = ScreeningDomain.values.byName(item['domain'] as String);
    final number = item['question'] as int;
    final question = ScreeningQuestions.content[domain]![number - 1];
    final raw = item['guidance'] as String?;
    if (raw == null) {
      return ActivityGuidance('Q$number', [
        ActivityGuidanceSection('Question', [question]),
        const ActivityGuidanceSection('Supporting Video', [
          'Client-supplied supporting video. Watch together if your child is interested. Participation is optional.',
        ]),
      ]);
    }
    var title = 'Q$number';
    final sections = <String, List<String>>{};
    String? current;
    for (final sourceLine in raw.split(RegExp(r'\r?\n'))) {
      final line = sourceLine.trim();
      if (line.isEmpty ||
          RegExp(
            r'^concern\s+response\s*:',
            caseSensitive: false,
          ).hasMatch(line)) {
        continue;
      }
      if (current == null && RegExp(r'^Q\d+\b').hasMatch(line)) {
        title = line;
        continue;
      }
      final colon = line.indexOf(':');
      final heading = colon < 0
          ? null
          : headings[line.substring(0, colon).toLowerCase()];
      if (heading != null) {
        current = heading;
        sections.putIfAbsent(heading, () => []);
        final text = line.substring(colon + 1).trim();
        if (text.isNotEmpty) sections[heading]!.add(text);
      } else {
        // Preserve subheadings such as Speech Q9's "Try sound turns:" verbatim.
        current ??= 'Guidance';
        sections.putIfAbsent(current, () => []).add(line);
      }
    }
    sections.putIfAbsent('Question', () => [question]);
    return ActivityGuidance(title, [
      for (final entry in sections.entries)
        ActivityGuidanceSection(entry.key, List.unmodifiable(entry.value)),
    ]);
  }
}

String activityDomainLabel(String domain) =>
    '${domain[0].toUpperCase()}${domain.substring(1)}';
