import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../info_card.dart';
import '../primary_button.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });
  final String title, message;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => InfoCard(
    title: title,
    message: message,
    icon: LucideIcons.sprout,
    child: action == null
        ? null
        : PrimaryButton(label: action!, onPressed: onAction),
  );
}
