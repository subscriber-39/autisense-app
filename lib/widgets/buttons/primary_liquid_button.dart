import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design/app_gradients.dart';
import '../../core/design/app_motion.dart';
import '../../core/design/app_radius.dart';
import '../../core/l10n/app_localizations.dart';

class PrimaryLiquidButton extends StatefulWidget {
  const PrimaryLiquidButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  @override
  State<PrimaryLiquidButton> createState() => _PrimaryLiquidButtonState();
}

class _PrimaryLiquidButtonState extends State<PrimaryLiquidButton> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    final scheme = Theme.of(context).colorScheme;
    return AnimatedScale(
      scale: pressed && enabled ? .97 : 1,
      duration: AppMotion.duration(context),
      child: AnimatedContainer(
        duration: AppMotion.duration(context),
        decoration: BoxDecoration(
          borderRadius: AppRadius.button,
          gradient: enabled ? AppGradients.action : null,
          color: enabled ? null : scheme.surfaceContainerHighest,
          border: Border.all(
            color: enabled
                ? Colors.white.withValues(alpha: .18)
                : scheme.outlineVariant,
          ),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(
                      alpha: pressed ? .08 : .18,
                    ),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : [],
        ),
        child: Listener(
          onPointerDown: (_) => setState(() => pressed = true),
          onPointerUp: (_) => setState(() => pressed = false),
          onPointerCancel: (_) => setState(() => pressed = false),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              disabledForegroundColor: scheme.onSurfaceVariant,
              shadowColor: Colors.transparent,
              minimumSize: const Size(double.infinity, 54),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
            ),
            onPressed: !enabled
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    widget.onPressed!();
                  },
            child: widget.loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: context.tr('Loading'),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, size: 20),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          context.tr(widget.label),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
