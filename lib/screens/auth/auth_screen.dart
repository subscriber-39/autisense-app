import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';

import '../../services/service_error.dart';
import 'password_reset_dialog.dart';

import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../state/app_state.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/info_card.dart';
import '../../widgets/brand_logo.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController(),
      phone = TextEditingController();
  bool login = true, hidden = true, busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in [name, email, password, confirm, phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    final state = AppScope.of(context);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await state.authenticate(
        register: !login,
        email: email.text.trim(),
        password: password.text,
        name: name.text.trim(),
        phone: phone.text.trim(),
      );
    } catch (failure) {
      if (mounted) {
        setState(() => error = serviceError(failure));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('AutiSense')),
    body: SafeArea(
      child: ScreenContent(
        children: [
          const BrandLogo(height: 130),
          const SizedBox(height: 16),
          AppText(
            login ? 'Welcome back' : 'Create your account',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const AppText('A little understanding. A meaningful next step.'),
          const SizedBox(height: 12),
          const AppText(
            'Sign in to securely save your child profiles and screening history.',
          ),
          const SizedBox(height: 24),
          Form(
            key: form,
            child: AutofillGroup(
              child: Column(
                children: [
                  if (!login)
                    AppTextField(
                      controller: name,
                      label: 'Full Name',
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter your full name.'
                          : null,
                    ),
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
                  AppTextField(
                    controller: password,
                    label: 'Password',
                    obscureText: hidden,
                    validator: (v) => (v?.length ?? 0) >= 8
                        ? null
                        : 'Use at least 8 characters.',
                    suffixIcon: IconButton(
                      tooltip: context.tr(
                        hidden ? 'Show password' : 'Hide password',
                      ),
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(hidden ? LucideIcons.eye : LucideIcons.eyeOff),
                    ),
                  ),
                  if (!login) ...[
                    AppTextField(
                      controller: confirm,
                      label: 'Confirm Password',
                      obscureText: hidden,
                      validator: (v) =>
                          v != null && v.isNotEmpty && v == password.text
                          ? null
                          : 'Passwords must match.',
                    ),
                    AppTextField(
                      controller: phone,
                      label: 'Phone (optional)',
                      keyboardType: TextInputType.phone,
                    ),
                  ],
                  if (login)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: busy
                            ? null
                            : () => showDialog<void>(
                                context: context,
                                builder: (_) => PasswordResetDialog(
                                  authService: AppScope.of(context).authService,
                                  initialEmail: email.text.trim(),
                                ),
                              ),
                        child: const AppText('Forgot Password?'),
                      ),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: AppText(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  PrimaryButton(
                    label: login ? 'Sign In' : 'Create Account',
                    loading: busy,
                    onPressed: submit,
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            setState(() {
                              login = !login;
                              error = null;
                              password.clear();
                              confirm.clear();
                            });
                            form.currentState?.reset();
                          },
                    child: AppText(login ? 'Register' : 'Back to Sign In'),
                  ),
                ],
              ),
            ),
          ),
          const InfoCard(
            title: 'Here to support you',
            message: AppStrings.disclaimer,
          ),
        ],
      ),
    ),
  );
}
