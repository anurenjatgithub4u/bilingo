import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/word_service.dart';
import 'app_theme.dart';
import 'mascot.dart';

/// Shows [child] normally; while notifications are off (and the reminder is
/// not put off with "Later"), shows the notifications card in its place.
///
/// Without notifications BiLingo can show no words on unlock and give no
/// warning in the apps the learner picked, so the card says exactly that.
/// [footer] keeps the replaced card's own buttons reachable meanwhile.
class NotificationsGate extends StatefulWidget {
  const NotificationsGate({
    super.key,
    required this.child,
    this.footer,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 4),
    this.service = const WordService(),
  });

  final Widget child;
  final Widget? footer;

  /// Space around the card, to line up with what it replaces.
  final EdgeInsets padding;
  final WordService service;

  @override
  State<NotificationsGate> createState() => _NotificationsGateState();
}

class _NotificationsGateState extends State<NotificationsGate>
    with WidgetsBindingObserver {
  static const _snoozeKey = 'notificationsCardSnoozedUntil';
  static const _snooze = Duration(days: 3);

  WordState? _state;
  bool _snoozed = false;

  /// Notifications were off while this card was up.
  bool _askedOff = false;

  /// The tracked apps, for their names and icons; null until loaded.
  List<InstalledApp>? _apps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system settings: the card goes as soon as they are on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final until = prefs.getInt(_snoozeKey) ?? 0;
    WordState? state;
    try {
      state = await widget.service.getState();
    } catch (_) {
      // No native side (tests): nothing to remind about.
    }
    // Turned on in Settings after this card asked: start words and app
    // warnings, which onboarding left off without the permission.
    if (state != null &&
        state.notificationsGranted &&
        !state.enabled &&
        _askedOff) {
      _askedOff = false;
      try {
        state = await widget.service.update(enabled: true);
      } catch (_) {
        // No native side.
      }
    }
    if (state != null && !state.notificationsGranted) _askedOff = true;
    if (!mounted) return;
    setState(() {
      _state = state;
      _snoozed = DateTime.now().millisecondsSinceEpoch < until;
    });
    if (state != null &&
        !state.notificationsGranted &&
        _apps == null &&
        state.trackedApps.isNotEmpty) {
      _loadApps(state.trackedApps);
    }
  }

  Future<void> _loadApps(Set<String> tracked) async {
    try {
      final all = await widget.service.installedApps();
      if (!mounted) return;
      setState(
        () => _apps = [
          for (final a in all)
            if (tracked.contains(a.package)) a,
        ],
      );
    } catch (_) {
      if (mounted) setState(() => _apps = const []);
    }
  }

  Future<void> _turnOn() async {
    HapticFeedback.selectionClick();
    try {
      final granted = await widget.service.requestNotificationPermission();
      // Once denied, Android stops asking: the switch is in Settings.
      if (!granted) {
        await widget.service.openNotificationSettings();
        return; // Picked up on resume.
      }
      // Skipped in onboarding, the service was left off: start it now.
      await widget.service.update(enabled: true);
    } catch (_) {
      // No native side.
    }
    await _load();
  }

  Future<void> _later() async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _snoozeKey,
      DateTime.now().add(_snooze).millisecondsSinceEpoch,
    );
    if (mounted) setState(() => _snoozed = true);
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final off = state != null && !state.notificationsGranted && !_snoozed;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: off
          ? _NotificationsOffCard(
              key: const ValueKey('off'),
              onUnlock: state.onUnlock,
              apps: state.trackedApps.isEmpty ? const [] : _apps,
              hasApps: state.trackedApps.isNotEmpty,
              limitMinutes: state.limitMinutes,
              onTurnOn: _turnOn,
              onLater: _later,
              footer: widget.footer,
              padding: widget.padding,
            )
          : KeyedSubtree(key: const ValueKey('on'), child: widget.child),
    );
  }
}

class _NotificationsOffCard extends StatelessWidget {
  const _NotificationsOffCard({
    super.key,
    required this.onUnlock,
    required this.apps,
    required this.hasApps,
    required this.limitMinutes,
    required this.onTurnOn,
    required this.onLater,
    required this.padding,
    this.footer,
  });

  final EdgeInsets padding;
  final bool onUnlock;
  final List<InstalledApp>? apps;
  final bool hasApps;
  final int limitMinutes;
  final VoidCallback onTurnOn;
  final VoidCallback onLater;
  final Widget? footer;

  static const _alert = Color(0xFFE5484D);

  String get _appNames {
    final names = [for (final a in apps ?? const <InstalledApp>[]) a.label];
    if (names.isEmpty) return 'the apps you picked';
    if (names.length <= 2) return names.join(' and ');
    return '${names.take(2).join(', ')} and ${names.length - 2} more';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: padding,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _alert.withValues(alpha: 0.45), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _alert.withValues(alpha: 0.25),
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Mascot(size: 52, mood: GhostMood.sad, still: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.notifications_off_rounded,
                              size: 18,
                              color: _alert,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Notifications are off',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Turn them on so I can:',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (onUnlock)
                _Perk(
                  icon: Icons.lock_open_rounded,
                  text: 'Show you a new word when you unlock',
                ),
              if (hasApps)
                _Perk(
                  icon: Icons.hourglass_bottom_rounded,
                  text: 'Warn you after $limitMinutes min in $_appNames',
                  apps: apps,
                ),
              if (!onUnlock && !hasApps)
                const _Perk(
                  icon: Icons.local_fire_department_rounded,
                  text: 'Remind you before your streak ends',
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kBrandBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: onTurnOn,
                      icon: const Icon(Icons.notifications_active_rounded),
                      label: const Text('Turn on'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 46),
                    ),
                    onPressed: onLater,
                    child: Text('Later', style: TextStyle(color: muted)),
                  ),
                ],
              ),
              if (footer case final f?) ...[
                const SizedBox(height: 8),
                Divider(height: 1, color: theme.colorScheme.outlineVariant),
                const SizedBox(height: 4),
                f,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One thing the learner gets back with notifications on.
class _Perk extends StatelessWidget {
  const _Perk({required this.icon, required this.text, this.apps});

  final IconData icon;
  final String text;

  /// Tracked apps, shown as small icons after the text.
  final List<InstalledApp>? apps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = (apps ?? const <InstalledApp>[]).take(4).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: kBrandBlue.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: kBrandBlue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final a in shown)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.memory(a.icon, width: 22, height: 22),
              ),
            ),
        ],
      ),
    );
  }
}
