import 'package:flutter/material.dart';

import '../../core/design/app_gradients.dart';
import '../../core/design/app_radius.dart';
import '../../core/design/app_shadows.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.accent = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool accent;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      gradient: accent ? AppGradients.surface(context) : null,
      borderRadius: AppRadius.card,
      border: Border.all(
        color: Theme.of(context).colorScheme.outlineVariant
            .withValues(alpha: .65),
      ),
      boxShadow: AppShadows.card(context),
    ),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: AppRadius.card,
      child: Padding(padding: padding, child: child),
    ),
  );
}
