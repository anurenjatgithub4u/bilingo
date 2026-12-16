import 'package:flutter/material.dart';

import '../services/referrals.dart';
import '../services/social_store.dart';
import 'app_theme.dart';
import 'invite_ui.dart';
import 'auth_screens.dart';

const _tierColors = [
  Color(0xFFCD7F32), // Bronze
  Color(0xFF9EA7B3), // Silver
  Color(0xFFFFB627), // Gold
  Color(0xFF2EC4B6), // Emerald
  Color(0xFF7C9BFF), // Diamond
];

Color tierColor(int tier) => _tierColors[tier.clamp(0, _tierColors.length - 1)];

/// This week's league: the learner's group, ranked, with the places that
/// move up and down. Asks to join first, under a chosen name.
class LeaguesScreen extends StatelessWidget {
  const LeaguesScreen({super.key});

  @override
  Widget build(BuildContext context) => GradientBackground(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Leagues'),
        actions: [
          ListenableBuilder(
            listenable: SocialStore.instance,
            builder: (context, _) => SocialStore.instance.optIn
                ? PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'leave') SocialStore.instance.setOptIn(false);
                      if (v == 'name') _editName(context);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'name',
                        child: Text('Change my name'),
                      ),
                      PopupMenuItem(
                        value: 'leave',
                        child: Text('Leave leagues'),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: SocialStore.instance,
        builder: (context, _) =>
            SocialStore.instance.optIn ? const _League() : const _JoinLeague(),
      ),
    ),
  );
}

Future<void> _editName(BuildContext context) async {
  final s = SocialStore.instance;
  final field = TextEditingController(text: s.name);
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Your name in leagues'),
      content: TextField(
        controller: field,
        maxLength: 20,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'A first name or nickname'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, field.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  field.dispose();
  if (name != null) await s.setOptIn(true, name: name);
}

class _JoinLeague extends StatefulWidget {
  const _JoinLeague();

  @override
  State<_JoinLeague> createState() => _JoinLeagueState();
}

class _JoinLeagueState extends State<_JoinLeague> {
  late final _name = TextEditingController(text: SocialStore.instance.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (!await askToSignIn(context, SignInReason.leagues) || !mounted) return;
    await SocialStore.instance.setOptIn(true, name: _name.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      children: [
        const Icon(
          Icons.emoji_events_rounded,
          size: 84,
          color: Color(0xFFFFB627),
        ),
        const SizedBox(height: 8),
        Text(
          'Weekly leagues',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Learn alongside up to 30 people each week. Earn XP from lessons, '
          'revisions and quests. The top $kPromote move up a league when the '
          'week ends, from Bronze to Diamond.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(color: muted),
        ),
        const SizedBox(height: 22),
        TextField(
          controller: _name,
          maxLength: 20,
          decoration: const InputDecoration(
            labelText: 'Your name in leagues',
            helperText: 'Only this name and your week\'s XP are shown.',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: kBrandBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: _join,
          child: const Text('Join leagues'),
        ),
      ],
    );
  }
}

class _League extends StatelessWidget {
  const _League();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = SocialStore.instance;
    final muted = theme.colorScheme.onSurfaceVariant;
    final color = tierColor(s.tier);
    final group = s.group;
    final result = s.lastResult;
    final days = leagueDaysLeft(DateTime.now());
    final demoteFrom = group.length > kPromote + kDemote
        ? group.length - kDemote
        : group.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: color.withValues(alpha: 0.6), width: 2),
          ),
          child: Row(
            children: [
              Icon(Icons.shield_rounded, size: 54, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.tierName} League',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${s.weekXp} XP this week · '
                      '${days == 1 ? 'ends today' : '$days days left'}',
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (result != null) ...[
          const SizedBox(height: 10),
          _ResultBanner(result: result),
        ],
        const SizedBox(height: 16),
        if (group.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Earn some XP this week and you will be placed in a group.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: muted),
            ),
          )
        else
          for (var i = 0; i < group.length; i++) ...[
            if (i == kPromote && group.length > kPromote)
              const _Zone(text: 'Promotion zone', color: Color(0xFF58CC02)),
            if (i == demoteFrom && demoteFrom < group.length)
              _Zone(text: 'Demotion zone', color: theme.colorScheme.error),
            _Row(rank: i + 1, standing: group[i], color: color),
          ],
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result});

  final Map<String, dynamic> result;

  @override
  Widget build(BuildContext context) {
    final change = (result['change'] as num?)?.toInt() ?? 0;
    final rank = result['rank'];
    final text = switch (change) {
      > 0 => 'Last week you came #$rank and moved up a league!',
      < 0 => 'Last week you came #$rank and moved down. You can climb back!',
      _ => 'Last week you came #$rank and kept your league.',
    };
    return GlassCard(
      child: Row(
        children: [
          Icon(
            change > 0
                ? Icons.trending_up_rounded
                : change < 0
                ? Icons.trending_down_rounded
                : Icons.trending_flat_rounded,
            color: change > 0
                ? const Color(0xFF58CC02)
                : change < 0
                ? Theme.of(context).colorScheme.error
                : kBrandBlue,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _Zone extends StatelessWidget {
  const _Zone({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Divider(color: color, thickness: 2)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 1,
            ),
          ),
        ),
        Expanded(child: Divider(color: color, thickness: 2)),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.rank, required this.standing, required this.color});

  final int rank;
  final Standing standing;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: standing.me
            ? kBrandBlue.withValues(alpha: 0.16)
            : theme.colorScheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: standing.me ? Border.all(color: kBrandBlue, width: 2) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '$rank',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: rank <= 3 ? color : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              standing.me ? '${standing.name} (you)' : standing.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (standing.streak > 0) ...[
            const Icon(
              Icons.local_fire_department_rounded,
              size: 18,
              color: Color(0xFFFF9F1C),
            ),
            Text('${standing.streak}  '),
          ],
          Text(
            '${standing.xp} XP',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Friends: add one by their invite code, then see their streak and week.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _field = TextEditingController();
  String? _message;
  bool _good = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (!await askToSignIn(context, SignInReason.friends) || !mounted) return;
    final result = await SocialStore.instance.addFriend(_field.text);
    if (!mounted) return;
    setState(() {
      _good = result == RedeemResult.sent;
      _message = switch (result) {
        RedeemResult.sent =>
          'Request sent. Your friend appears here once matched.',
        RedeemResult.invalid => 'Codes have 6 letters and digits.',
        RedeemResult.own => 'That is your own code.',
        RedeemResult.already ||
        RedeemResult.offline => 'Could not send it. Check your connection.',
      };
      if (_good) _field.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Friends'),
        ),
        body: ListenableBuilder(
          listenable: SocialStore.instance,
          builder: (context, _) {
            final friends = SocialStore.instance.friends;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add a friend',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ask for their invite code, from Profile › Invite friends.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 10),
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
                              onSubmitted: (_) => _add(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(72, 52),
                            ),
                            onPressed: _add,
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                      if (_message case final m?) ...[
                        const SizedBox(height: 6),
                        Text(
                          m,
                          style: TextStyle(
                            color: _good
                                ? const Color(0xFF58CC02)
                                : theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      TextButton.icon(
                        onPressed: () => showInviteSheet(context),
                        icon: const Icon(Icons.qr_code_rounded),
                        label: const Text('Share my code'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (friends.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No friends yet. Learning with a friend keeps you both '
                      'going.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                    ),
                  )
                else ...[
                  Text(
                    'This week',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < friends.length; i++)
                    _Row(rank: i + 1, standing: friends[i], color: kBrandBlue),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
