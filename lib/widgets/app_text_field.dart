import 'package:flutter/material.dart';

import '../core/l10n/app_localizations.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.readOnly = false,
    this.onTap,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool obscureText, readOnly;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      validator: validator == null
          ? null
          : (value) {
              final error = validator!(value);
              return error == null ? null : context.tr(error);
            },
      obscureText: obscureText,
      keyboardType: keyboardType,
      textDirection:
          keyboardType == TextInputType.emailAddress ||
              keyboardType == TextInputType.url ||
              obscureText
          ? TextDirection.ltr
          : null,
      maxLines: maxLines,
      maxLength: maxLength,
      readOnly: readOnly,
      onTap: onTap,
      autocorrect: !obscureText,
      enableSuggestions: !obscureText,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: context.tr(label),
        suffixIcon: suffixIcon,
        errorMaxLines: 3,
      ),
    ),
  );
}
