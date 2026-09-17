import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'info_card.dart';
import 'primary_button.dart';

class DataStatus extends StatelessWidget {
  const DataStatus({super.key});
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.loadingChildren || state.loadingSessions)
          const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(
              semanticsLabel: 'Loading saved profiles and screenings',
            ),
          ),
        if (state.dataError != null || state.sessionError != null)
          InfoCard(
            title: 'Unable to load saved data',
            message: state.dataError ?? state.sessionError!,
            child: PrimaryButton(
              label: 'Retry loading',
              onPressed: state.retryData,
            ),
          ),
        if (state.fromCache || state.pendingWrites)
          InfoCard(
            title: state.pendingWrites
                ? 'Changes awaiting sync'
                : 'Showing saved information',
            message: 'Connect to the internet to check for updates and confirm your latest changes are saved.',
            icon: LucideIcons.cloudOff,
          ),
      ],
    );
  }
}
