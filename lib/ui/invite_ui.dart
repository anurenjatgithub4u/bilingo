import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/premium_store.dart';
import '../services/progress_store.dart';
import '../services/referrals.dart';
import '../services/streak.dart';
import 'app_theme.dart';
import 'progress_share.dart';
import 'auth_screens.dart';

/// Invite friends: the learner's code, friends who joined, Premium earned,
/// and a place to enter a friend's code.
Future<void> showInviteSheet(BuildContext context) async {
  if (!await askToSignIn(context, SignInReason.invites)) return;
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: const _InviteSheet(),
    ),
  );
}

class _InviteSheet extends StatefulWidget {
  const _InviteSheet();

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _field = TextEditingController();
  String? _message;
  bool _messageGood = false;
  bool _busy = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    setState(() => _busy = true);
    final result = await Referrals.instance.redeem(_field.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _messageGood = result == RedeemResult.sent;
      _message = switch (result) {
        RedeemResult.sent =>
          'Code sent! Your week of Premium starts as soon as it is checked.',
        RedeemResult.invalid =>
          'That is not a code. Codes have 6 letters and digits.',
        RedeemResult.own =>
          'That is your own code. Share it with a friend instead.',
        RedeemResult.already => 'You have already used an invite code.',
        RedeemResult.offline =>
          'Could not send it. Check your connection and try again.',
      };
    });
  }

  Future<void> _share() => shareProgress(
    context,
    Brag.streak(
      ProgressStore.instance.streakOf(learningSubject()),
      learningName(learningSubject()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListenableBuilder(
      listenable: Listenable.merge([Referrals.instance, PremiumStore.instance]),
      builder: (context, _) {
        final r = Referrals.instance;
        final until = PremiumStore.instance.bonusUntil;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invite friends',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'When a friend joins with your code, you both get '
                  '${Referrals.rewardDays} days of Premium.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: kBrandBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Your code',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        r.code ?? '……',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4,
                          color: kBrandBlue,
                        ),
                      ),
                      if (r.code == null)
                        Text(
                          'Your code appears here once you are online.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: kBrandBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(46),
                              ),
                              onPressed: _share,
                              icon: const Icon(Icons.share_rounded),
                              label: const Text('Invite'),
                            ),
                          ),
                          if (r.code != null) ...[
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              tooltip: 'Copy code',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: r.code!));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Code copied')),
                                );
                              },
                              icon: const Icon(Icons.copy_rounded),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  r.count == 1
                      ? '1 friend joined with your code'
                      : '${r.count} friends joined with your code',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (until != null)
                  Text(
                    'Premium from invites until '
                    '${until.day}/${until.month}/${until.year}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF58CC02),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 22),
                if (r.usedCode == null) ...[
                  Text(
                    'Got a code from a friend?',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _field,
                          textCapitalization: TextCapitalization.characters,
                          autocorrect: false,
                          maxLength: 8,
                          decoration: const InputDecoration(
                            hintText: 'ABC234',
                            counterText: '',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _redeem(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(80, 52),
                        ),
                        onPressed: _busy ? null : _redeem,
                        child: Text(_busy ? '…' : 'Use'),
                      ),
                    ],
                  ),
                ] else
                  Text(
                    'You joined with code ${r.usedCode}.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                if (_message case final m?) ...[
                  const SizedBox(height: 8),
                  Text(
                    m,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: _messageGood
                          ? const Color(0xFF58CC02)
                          : theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
