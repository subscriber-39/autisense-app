import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/l10n/app_localizations.dart';

/// Included on Home only when the secure backend is explicitly enabled.
class DeleteChildAction extends StatefulWidget {
  const DeleteChildAction({
    super.key,
    required this.name,
    required this.onDelete,
  });
  final String name;
  final Future<void> Function() onDelete;
  @override
  State<DeleteChildAction> createState() => _DeleteState();
}

class _DeleteState extends State<DeleteChildAction> {
  bool busy = false;
  Future<void> confirm() async {
    if (busy) return;
    var permanent = false;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const AppText('Delete Child Profile?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                AppText(
                  'Are you sure you want to permanently delete this child profile and its associated records? This action cannot be undone.',
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: permanent,
                  onChanged: (v) => update(() => permanent = v == true),
                  title: const AppText('I confirm permanent deletion.'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: permanent ? () => Navigator.pop(dialog, true) : null,
              child: const AppText('Delete Child'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.onDelete();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText(
              'Deletion is not confirmed. Please retry. If server deletion completed, local cleanup will be retried.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.tr('Delete Child'),
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    onPressed: busy ? null : confirm,
    icon: busy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(LucideIcons.trash2, size: 20),
  );
}
