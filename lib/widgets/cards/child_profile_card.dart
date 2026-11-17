import '../../services/child_deletion_service.dart';
import '../delete_child_action.dart';
import '../child_archive_action.dart';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../models/child_profile.dart';
import 'glass_card.dart';
import '../child_avatar.dart';
import '../../screens/child_registration/child_registration_screen.dart';

class ChildProfileCard extends StatelessWidget {
  const ChildProfileCard({super.key, required this.onAdd, this.phase});
  final VoidCallback onAdd;
  final int? phase;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context),
        child = AppScope.of(context).selectedChild!;
    return GlassCard(
      accent: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                tooltip: context.tr('Change photo'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ChildPhotoScreen(
                      childId: child.id,
                      owner: app.user!.uid,
                    ),
                  ),
                ),
                icon: ChildAvatar(childId: child.id),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'Active child',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      child.fullName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      ChildProfile.ageLabel(child.dateOfBirth, DateTime.now()),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.tr('Edit Child'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(LucideIcons.pencil, size: 20),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ChildRegistrationScreen(editing: child),
                  ),
                ),
              ),
              if (childDeletionEnabled)
                DeleteChildAction(
                  name: child.fullName,
                  onDelete: () => app.deleteChild(child),
                ),
              if (app.children.length > 1)
                IconButton(
                  tooltip: context.tr('Switch child'),
                  icon: const Icon(LucideIcons.chevronsUpDown, size: 20),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    builder: (sheet) => SafeArea(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const AppText('Select child'),
                              for (final value in app.children)
                                ListTile(
                                  leading: ChildAvatar(
                                    childId: value.id,
                                    radius: 18,
                                  ),
                                  title: Text(value.fullName),
                                  trailing: value.id == child.id
                                      ? const Icon(LucideIcons.check)
                                      : null,
                                  onTap: () {
                                    app.selectChild(value.id);
                                    Navigator.pop(sheet);
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                labelStyle: Theme.of(context).textTheme.labelMedium,
                avatar: const Icon(LucideIcons.sprout, size: 16),
                label: AppText(
                  phase == null ? 'Profile complete' : 'Phase $phase',
                ),
              ),
              OutlinedButton.icon(
                onPressed: onAdd,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: Theme.of(context).textTheme.labelLarge,
                ),
                icon: const Icon(LucideIcons.plus, size: 17),
                label: const AppText('Add another child'),
              ),
              ChildArchiveAction(key: ValueKey(child.id), child: child),
            ],
          ),
        ],
      ),
    );
  }
}
