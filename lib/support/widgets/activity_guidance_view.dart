import 'package:flutter/material.dart';

import '../models/activity_guidance.dart';

/// Supplied English guidance stays LTR within the application's RTL layout.
class ActivityGuidanceView extends StatelessWidget {
  const ActivityGuidanceView({super.key, required this.guidance});
  final ActivityGuidance guidance;
  Widget paragraph(String text, TextStyle? style) {
    final prefix = RegExp(r'^[A-Z][A-Za-z ]{1,48}:').firstMatch(text);
    if (prefix == null) {
      return Text(text, style: style?.copyWith(fontWeight: FontWeight.normal));
    }
    return Text.rich(
      TextSpan(
        style: style?.copyWith(fontWeight: FontWeight.normal),
        children: [
          TextSpan(
            text: text.substring(0, prefix.end),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: text.substring(prefix.end)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            guidance.questionTitle,
            style: theme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          for (final section in guidance.sections)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${section.heading}:',
                    style: theme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < section.lines.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: section.numbered || section.bulleted
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: MediaQuery.textScalerOf(context)
                                      .scale(28),
                                  child: Text(
                                    section.numbered ? '${i + 1}.' : '•',
                                    style: theme.bodyMedium,
                                  ),
                                ),
                                Expanded(
                                  child: paragraph(
                                    section.lines[i],
                                    theme.bodyMedium,
                                  ),
                                ),
                              ],
                            )
                          : paragraph(section.lines[i], theme.bodyMedium),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
