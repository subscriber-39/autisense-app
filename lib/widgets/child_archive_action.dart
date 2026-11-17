import 'package:flutter/material.dart';

import '../core/l10n/app_localizations.dart';
import '../models/child_profile.dart';
import '../state/app_state.dart';

class ChildArchiveAction extends StatefulWidget {
  const ChildArchiveAction({
    super.key,
    required this.child,
    this.restore = false,
  });
  final ChildProfile child;
  final bool restore;
  @override
  State<ChildArchiveAction> createState() => _ArchiveActionState();
}

class _ArchiveActionState extends State<ChildArchiveAction> {
  bool busy = false;
  Future<void> run() async {
    if (busy) return;
    final app = AppScope.of(context);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: AppText(
          widget.restore ? 'Restore Child Profile?' : 'Archive Child Profile?',
        ),
        content: AppText(
          widget.restore
              ? 'This profile will appear in your active child list again. Existing records are preserved.'
              : 'This hides the profile from your active child list. It does not delete any records or photos. You can restore it from Archived children in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: AppText(widget.restore ? 'Restore Child' : 'Archive Child'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => busy = true);
    try {
      await app.archiveChild(widget.child, archived: !widget.restore);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText(
              'Profile status is not confirmed. Connect to the internet and retry. No records were deleted.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: busy ? null : run,
    icon: busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(
            widget.restore ? Icons.unarchive_outlined : Icons.archive_outlined,
            size: 20,
          ),
    label: AppText(widget.restore ? 'Restore Child' : 'Archive Child'),
  );
}

class ArchivedChildrenScreen extends StatelessWidget {
  const ArchivedChildrenScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const AppText('Archived children')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const AppText(
              'Archiving is reversible. Child profiles, screening history, photos and activity records are preserved. Archiving is not permanent deletion.',
            ),
            if (app.loadingChildren) const LinearProgressIndicator(),
            if (app.dataError != null) ...[
              const AppText('Profiles could not load. Please retry.'),
              TextButton(
                onPressed: app.retryData,
                child: const AppText('Retry'),
              ),
            ],
            if (app.archivedChildren.isEmpty && !app.loadingChildren)
              const AppText('No archived child profiles.'),
            for (final child in app.archivedChildren)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.fullName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      ChildArchiveAction(
                        key: ValueKey(child.id),
                        child: child,
                        restore: true,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
