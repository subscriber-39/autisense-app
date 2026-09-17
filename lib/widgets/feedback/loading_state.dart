import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label = 'Loading'});
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    excludeSemantics: true,
    liveRegion: true,
    label: context.tr(label),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const LinearProgressIndicator(minHeight: 3),
          const SizedBox(height: 16),
          Text(context.tr(label)),
          const SizedBox(height: 16),
          for (final width in [1.0, .75])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FractionallySizedBox(
                widthFactor: width,
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
