import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/l10n/app_localizations.dart';

enum FeedbackKind { success, warning, error, info }

void showAppFeedback(
  BuildContext context,
  String message, {
  FeedbackKind kind = FeedbackKind.info,
}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: scheme.inverseSurface,
      content: Row(
        children: [
          Icon(
            switch (kind) {
              FeedbackKind.success => LucideIcons.circleCheck,
              FeedbackKind.warning => LucideIcons.triangleAlert,
              FeedbackKind.error => LucideIcons.circleAlert,
              FeedbackKind.info => LucideIcons.info,
            },
            color: scheme.onInverseSurface,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.tr(message),
              style: TextStyle(color: scheme.onInverseSurface),
            ),
          ),
        ],
      ),
    ),
  );
}
