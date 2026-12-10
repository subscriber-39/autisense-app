import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';

class AccountDeletionRequest extends StatefulWidget {
  const AccountDeletionRequest({super.key});

  @override
  State<AccountDeletionRequest> createState() => _AccountDeletionRequestState();
}

class _AccountDeletionRequestState extends State<AccountDeletionRequest> {
  bool _busy = false;

  Future<void> _prepare() async {
    final app = AppScope.of(context);
    final owner = app.user?.uid;
    final auth = app.authService;
    if (_busy || owner == null || auth is! AccountReauthentication) return;
    setState(() => _busy = true);
    try {
      String password = '';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const AppText('Request permanent account deletion?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppText(
                  'An authorized administrator must verify and process this request. Permanent deletion covers your sign-in, parent account, child profiles, screenings and results, assessments, routines, participation, photos, local account data and reminders. Shared copies of reports are outside the app. Enter your current password to prepare the request.',
                ),
                TextField(
                  decoration: InputDecoration(
                    labelText: context.tr('Current password'),
                  ),
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (value) => password = value,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Verify and prepare request'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || app.user?.uid != owner) return;
      if (password.isEmpty) {
        _notice('Enter your current password to verify your account.');
        return;
      }
      await (auth as AccountReauthentication)
          .reauthenticate(owner, password)
          .timeout(app.writeTimeout);
      password = '';
      if (!mounted || app.user?.uid != owner) return;
      final copy = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const AppText('Account deletion request ready'),
          content: const AppText(
            'Copy the request and send it through the private support channel provided by your AutiSense administrator. The request contains your account ID. Keep it private and never send your password. Your account remains active while the administrator verifies and completes deletion.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const AppText('Close'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Copy request'),
            ),
          ],
        ),
      );
      if (!mounted || copy != true || app.user?.uid != owner) return;
      await Clipboard.setData(
        ClipboardData(
          text: 'AutiSense account deletion request\nAccount ID: $owner',
        ),
      );
      if (mounted) _notice('Request copied. Send it to your administrator.');
    } catch (_) {
      if (mounted) {
        _notice(
          'Could not prepare the request. Check your connection and password, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppText(message)));
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.person_remove_outlined),
    label: const AppText('Delete Account'),
    onPressed: _busy ? null : _prepare,
  );
}
