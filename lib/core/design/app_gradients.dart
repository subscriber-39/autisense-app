import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppGradients {
  static const action = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [CareColors.accent, CareColors.blue],
  );
  static LinearGradient surface(BuildContext context) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Theme.of(context).colorScheme.surface,
      Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .28),
    ],
  );
}
