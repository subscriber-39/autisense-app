import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/constants/app_strings.dart';
import '../../state/app_state.dart';
import '../../models/child_profile.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/data_status.dart';
import '../../widgets/screening_summary.dart';
import '../../widgets/cards/glass_card.dart';
import '../../widgets/cards/child_profile_card.dart';
import '../../core/design/app_motion.dart';
import '../../widgets/feedback/empty_state.dart';
import '../../support/widgets/support_scope.dart';
import '../../support/screens/exercise_screen.dart';
import '../screening/screening_navigation.dart';
import '../child_registration/child_registration_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;
  Future<void> register(BuildContext context) async {
    final child = await Navigator.push<ChildProfile>(
      context,
      MaterialPageRoute(builder: (_) => const ChildRegistrationScreen()),
    );
    if (child != null && context.mounted) {
      showComingSoon(context, 'Child profile added.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context),
        support = SupportScope.of(context),
        child = AppScope.of(context).selectedChild;
    final now = DateTime.now(), cycle = support?.data.latest;
    Future<void> startScreening() async {
      if (child == null) {
        await register(context);
        return;
      }
      await openScreening(context, onNavigate: onNavigate);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.duration(context),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - value)),
          child: child,
        ),
      ),
      child: ScreenContent(
        children: [
          AppText(
            'Hello, ${state.user?.name ?? 'Parent'}',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.25,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 6),
          AppText(
            'Small steps today. Support for their tomorrow.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          const DataStatus(),
          if (child == null)
            EmptyState(
              title: 'Every journey starts with understanding',
              message: 'Create your child’s profile to get ready for screening and personalized support.',
              action: 'Register Your Child',
              onAction: () => register(context),
            )
          else
            ChildProfileCard(
              onAdd: () => register(context),
              phase: cycle?.phaseLevel,
            ),
          GlassCard(
            accent: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.sun,
                      color: Theme.of(context).colorScheme.secondary,
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppText(
                        'Today’s routine',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AppText(
                  'A little progress, every day',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                AppText(
                  cycle == null
                      ? 'Build a supportive routine'
                      : 'Day ${cycle.currentDay(support!.data.days[cycle.cycleId] ?? {}, now)} of 15',
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label:
                      cycle != null &&
                          (support!.data.days[cycle.cycleId]?.values.any(
                                (day) => day.completions.isNotEmpty,
                              ) ??
                              false)
                      ? 'Continue Exercises'
                      : "Start Today's Exercises",
                  loading: support?.loading ?? false,
                  onPressed: () => openExercises(context),
                ),
              ],
            ),
          ),
          if (child != null && support != null)
            LayoutBuilder(
              builder: (context, box) => Wrap(
                spacing: 12,
                children: [
                  for (final metric in [
                    (
                      context.number(
                        support.data.totalExercises +
                            state.personalizedCompletedCount,
                      ),
                      'Activities completed',
                      LucideIcons.circleCheck,
                    ),
                    (
                      '${context.number(state.appOpenStreak)} ${context.tr(state.appOpenStreak == 1 ? 'day' : 'days')}',
                      'Current streak',
                      LucideIcons.flame,
                    ),
                  ])
                    SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(14) > 21
                          ? box.maxWidth
                          : (box.maxWidth - 12) / 2,
                      child: _HomeMetric(
                        value: metric.$1,
                        label: metric.$2,
                        icon: metric.$3,
                      ),
                    ),
                ],
              ),
            ),
          if (child != null) ScreeningSummary(onStart: startScreening),
          LayoutBuilder(
            builder: (context, box) {
              final stacked = MediaQuery.textScalerOf(context).scale(14) > 21;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final action in [
                    (
                      LucideIcons.clipboardCheck,
                      state.activeSession == null
                          ? 'Start Screening'
                          : 'Resume Screening',
                      startScreening,
                    ),
                    (
                      LucideIcons.chartNoAxesCombined,
                      'View Progress',
                      () async => onNavigate(2),
                    ),
                  ])
                    SizedBox(
                      width: stacked ? box.maxWidth : (box.maxWidth - 12) / 2,
                      child: _QuickAction(
                        icon: action.$1,
                        label: action.$2,
                        onTap: action.$3,
                      ),
                    ),
                ],
              );
            },
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => onNavigate(3),
              icon: const Icon(LucideIcons.mapPin, size: 18),
              label: const AppText('Find Specialist'),
            ),
          ),
          const SizedBox(height: 12),
          const InfoCard(
            title: 'A guide, with care',
            message: AppStrings.disclaimer,
            icon: LucideIcons.shieldCheck,
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: AnimatedSize(
        duration: AppMotion.duration(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 24,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              AppText(label, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
        ),
      ),
    ),
  );
}

class _HomeMetric extends StatelessWidget {
  const _HomeMetric({
    required this.value,
    required this.label,
    required this.icon,
  });
  final String value, label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                value,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 26, color: Theme.of(context).colorScheme.primary),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(14) * 3,
          child: AppText(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}
