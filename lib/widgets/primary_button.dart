import 'package:flutter/material.dart';

import 'buttons/primary_liquid_button.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  @override
  Widget build(BuildContext context) =>
      PrimaryLiquidButton(label: label, onPressed: onPressed, loading: loading);
}
