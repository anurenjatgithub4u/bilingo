import 'package:flutter/material.dart';

import '../app_info.dart';
import '../services/goals_store.dart';
import '../services/referrals.dart';
import '../services/word_service.dart';
import 'goals_ui.dart';
import 'mascot.dart';
import 'word_share.dart';

/// Something worth showing off: a streak, a badge, a finished lesson.
class Brag {
  const Brag({
    required this.big,
    required this.label,
    required this.line,
    required this.icon,
    required this.color,
  });

  /// A streak of [days] in [subject].
  factory Brag.streak(int days, String subject) => Brag(
    big: '$days',
    label: 'day streak',
    line: 'Learning $subject every day with BiLingo',
    icon: Icons.local_fire_department_rounded,
    color: const Color(0xFFFF9F1C),
  );

  /// Badge [a] at level [level].
  factory Brag.badge(Achievement a, int level) => Brag(
    big: a.name,
    label: 'Level $level badge',
    line: a.count(a.tiers[level - 1]),
    icon: achievementIcon(a.id),
    color: achievementColor(a.id),
  );

  /// The big number or name.
  final String big;
  final String label;
  final String line;
  final IconData icon;
  final Color color;

  String shareText(String? code) =>
      '$big $label on BiLingo! $line.\n\n'
      '${code == null ? 'Learn with me' : 'Join me with my invite code $code and we both get a week of Premium'}: '
      '${inviteLink(code)}';
}

/// Shares [brag] as a picture card with the learner's invite code.
Future<bool> shareProgress(
  BuildContext context,
  Brag brag, {
  WordService service = const WordService(),
}) async {
  final code = await Referrals.instance.myCode();
  if (!context.mounted) return false;
  final text = brag.shareText(code);
  try {
    final png = await renderShareImage(
      context,
      ProgressCard(brag: brag, code: code),
    );
    if (png != null) {
      await service.shareImage(png, text);
    } else {
      await service.shareText(text);
    }
    return true;
  } catch (_) {
    try {
      await service.shareText(text);
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// The shared picture: the mascot, the achievement, and how to join.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key, required this.brag, this.code});

  final Brag brag;
  final String? code;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ShareCard.width,
    height: ShareCard.height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [brag.color, const Color(0xFF7A5CFA)],
        ),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.white,
          fontFamily: 'Roboto',
          decoration: TextDecoration.none,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            children: [
              const Row(
                children: [
                  Text(
                    kAppName,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const Spacer(),
              const SizedBox(
                height: 110,
                child: FittedBox(
                  child: Mascot(size: 160, mood: GhostMood.love, still: true),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(brag.icon, color: Colors.white, size: 34),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      brag.big,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 46,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                brag.label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                brag.line,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.3),
              ),
              const Spacer(),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  code == null
                      ? 'Learn with me on BiLingo'
                      : 'Invite code $code · a week of Premium for both of us',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: brag.color,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
