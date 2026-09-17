import 'package:flutter/material.dart';

abstract final class AppShadows {
  static List<BoxShadow> card(BuildContext context) => [
    BoxShadow(
      color: Theme.of(context).colorScheme.shadow.withValues(alpha: .045),
      blurRadius: 24,
      offset: const Offset(0, 7),
    ),
  ];
}
