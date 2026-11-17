import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../services/parent_activity_planner.dart';

/// Build 11 archive only. Never silently convert parent choices into a generated
/// routine or edit historical selections/participation.
class ParentActivityPlannerCard extends StatelessWidget {
  const ParentActivityPlannerCard({super.key, required this.owner});
  final String owner;
  @override
  Widget build(BuildContext context) => const AppText(
    'Earlier parent-selected routines are retained in the saved-routine archive.',
  );
}

class ParentActivityPlannerScreen extends StatelessWidget {
  const ParentActivityPlannerScreen({
    super.key,
    required this.owner,
    required this.plan,
    required this.store,
  });
  final String owner;
  final ParentActivityPlan plan;
  final ParentActivityPlanner store;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Earlier parent-selected routine')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const AppText(
          'Saved historical record. These assignments are not a personalized screening-based routine.',
        ),
        for (var d = 1; d <= 15; d++)
          ListTile(
            title: AppText('Day $d'),
            subtitle: Text((plan.choices[d] ?? []).join(', ')),
          ),
      ],
    ),
  );
}
