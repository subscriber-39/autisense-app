import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';

class IconActionButton extends StatelessWidget {
  const IconActionButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: context.tr(label),
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
  );
}
