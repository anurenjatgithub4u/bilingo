import 'package:flutter/material.dart';

import '../services/account.dart';
import '../services/auth_service.dart';
import '../services/premium_store.dart';
import 'app_theme.dart';
import 'onboarding_screen.dart';

void _startAgain(NavigatorState navigator) => navigator.pushAndRemoveUntil(
  MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
  (_) => false,
);

/// Asks, saves the latest progress online, signs out and clears the phone
/// for whoever uses it next.
Future<void> confirmSignOut(BuildContext context) async {
  final sure = await _ask(
    context,
    title: 'Sign out?',
    body:
        'Your progress stays in your account. It is removed from this phone, '
        'so the next person starts fresh. Sign in again to get it back.',
    action: 'Sign out',
  );
  if (!sure || !context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);

  _showBusy(context, 'Saving your progress…');
  final saved = await Account.save();
  navigator.pop();
  if (!saved) {
    if (!context.mounted) return;
    final anyway = await _ask(
      context,
      title: 'Your latest progress isn’t saved',
      body:
          'BiLingo couldn’t reach your account. Anything since the last save '
          'will be lost if you sign out now. Connect to the internet and try '
          'again to keep it.',
      action: 'Sign out anyway',
      danger: true,
    );
    if (!anyway || !context.mounted) return;
  }

  if (!context.mounted) return;
  _showBusy(context, 'Signing out…');
  try {
    await Account.signOut();
    _startAgain(navigator);
  } catch (e) {
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(_reason(e))));
  }
}

String _reason(Object e) =>
    e is AuthException ? e.message : 'Something went wrong. Please try again.';

Future<bool> _ask(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: danger
                ? TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

void _showBusy(BuildContext context, String text) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => PopScope(
    canPop: false,
    child: AlertDialog(
      content: Row(
        children: [
          const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(width: 18),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  ),
);

/// Deleting the account for good: what goes, then proof that it is theirs.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({
    super.key,
    required this.email,
    required this.needsPassword,
    this.delete = Account.delete,
  });

  final String email;

  /// An email account confirms with its password, a Google one with Google.
  final bool needsPassword;
  final Future<void> Function({String? password}) delete;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _understood = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (widget.needsPassword && _password.text.isEmpty) {
      setState(() => _error = 'Enter your password to confirm.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.delete(
        password: widget.needsPassword ? _password.text : null,
      );
      _startAgain(navigator);
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _reason(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final red = theme.colorScheme.error;
    final paying = PremiumStore.instance.product != null;
    Widget point(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.remove_circle_outline_rounded, size: 20, color: red),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
    return PopScope(
      canPop: !_busy,
      child: GradientBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: const Text('Delete account'),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Text(
                  'This deletes ${widget.email.isEmpty ? 'your account' : widget.email} '
                  'for good. It can’t be undone.',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                point('Your words, XP, streaks, hearts and badges'),
                point('Your saved words and Read & Speak history'),
                point('Your league place, friends and invite code'),
                if (paying)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Your Premium subscription is with Google Play and keeps '
                      'renewing until you cancel it there.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _understood,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _understood = v ?? false),
                  title: const Text('I understand this can’t be undone'),
                ),
                if (widget.needsPassword) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    enabled: !_busy,
                    autofillHints: const [AutofillHints.password],
                    decoration: const InputDecoration(
                      labelText: 'Your password',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Google will ask you to choose this account again, to '
                      'confirm it’s you.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (_error case final e?) ...[
                  const SizedBox(height: 12),
                  Text(
                    e,
                    style: TextStyle(color: red, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 22),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: red,
                    foregroundColor: theme.colorScheme.onError,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _understood && !_busy ? _delete : null,
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Delete my account'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy ? null : () => Navigator.pop(context),
                  child: const Text('Keep my account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
