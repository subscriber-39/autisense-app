import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/service_error.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/primary_button.dart';

class PasswordResetDialog extends StatefulWidget {
  const PasswordResetDialog({
    super.key,
    required this.authService,
    this.initialEmail = '',
  });
  final AuthService authService;
  final String initialEmail;
  @override
  State<PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<PasswordResetDialog> {
  late final email = TextEditingController(text: widget.initialEmail);
  final form = GlobalKey<FormState>();
  bool busy = false, sent = false;
  String? error;
  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.authService.resetPassword(email.text.trim());
      if (mounted) setState(() => sent = true);
    } catch (e) {
      if (mounted) setState(() => error = serviceError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const AppText('Reset your password'),
    content: SingleChildScrollView(
      child: sent
          ? const AppText(
              'If an account exists for this email, you will receive password reset instructions. Please check your inbox and spam folder.',
            )
          : Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppTextField(
                    controller: email,
                    label: 'Email',
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) =>
                        v != null &&
                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(v.trim())
                        ? null
                        : 'Enter a valid email address.',
                  ),
                  if (error != null) AppText(error!),
                  PrimaryButton(
                    label: 'Send reset email',
                    loading: busy,
                    onPressed: send,
                  ),
                ],
              ),
            ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: AppText(sent ? 'Done' : 'Cancel'),
      ),
    ],
  );
}
