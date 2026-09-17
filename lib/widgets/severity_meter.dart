import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../ai/models/ml_screening_result.dart';

class SeverityMeter extends StatelessWidget {
  const SeverityMeter({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final selected = severityLabels.indexOf(label);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < 4; i++)
          Chip(
            avatar: i == selected
                ? const Icon(LucideIcons.check, size: 18)
                : null,
            label: AppText(['None', 'Mild', 'Moderate', 'Severe'][i]),
            backgroundColor: i == selected
                ? Theme.of(context).colorScheme.primaryContainer
                : null,
          ),
      ],
    );
  }
}
