import '../../widgets/brand_logo.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../widgets/language_selector.dart';
import '../../widgets/primary_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});
  final VoidCallback onComplete;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final controller = PageController();
  int page = 0;
  static const slides = [
    (
      LucideIcons.baby,
      'Understand Early Signs',
      'Every child develops in their own way. Learn about differences in communication, play, and behavior that may be early signs of autism.',
    ),
    (
      LucideIcons.clipboardCheck,
      'Simple Screening',
      'Guided questions help you understand developmental behaviors and explore next steps.',
    ),
    (
      LucideIcons.heart,
      'Support Their Progress',
      'Build a supportive routine with intervention exercises, progress tracking, and specialist support in future releases.',
    ),
  ];
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                if (page == 0) const Flexible(child: LanguageSelector()),
                const Spacer(),
                TextButton(
                  onPressed: widget.onComplete,
                  child: const AppText('Skip'),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: controller,
              itemCount: 3,
              onPageChanged: (value) => setState(() => page = value),
              itemBuilder: (context, index) {
                final slide = slides[index];
                return LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 56).clamp(
                          0,
                          double.infinity,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const BrandLogo(height: 180),
                          const SizedBox(height: 24),
                          AppText(
                            slide.$2,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          AppText(slide.$3, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Semantics(
            label: 'Page ${page + 1} of 3',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                3,
                (index) => Container(
                  margin: const EdgeInsets.all(4),
                  width: page == index ? 28 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: page == index
                        ? Theme.of(context).colorScheme.primary
                        : Colors.blueGrey.shade200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: PrimaryButton(
              label: page == 2 ? 'Get Started' : 'Continue',
              onPressed: () {
                if (page == 2) {
                  widget.onComplete();
                } else {
                  controller.nextPage(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  );
                }
              },
            ),
          ),
        ],
      ),
    ),
  );
}
