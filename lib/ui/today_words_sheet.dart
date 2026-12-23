import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/word_service.dart';
import 'app_theme.dart';
import 'malayalam_meaning.dart';
import 'patrol.dart' show shellTabRequest;
import 'topics.dart' show kLanguageFlags;

/// "You learned N words today": shown when the app opens or comes back, once
/// per new batch of words the phone showed on unlock since the last time.
class TodayWords {
  TodayWords._();

  static const _dateKey = 'today_words_seen_date';
  static const _countKey = 'today_words_seen_count';
  static bool _busy = false;

  static Future<void> maybeShow(NavigatorState navigator) async {
    if (_busy) return;
    _busy = true;
    try {
      final List<ShownWord> words;
      try {
        words = await const WordService().todayWords();
      } catch (_) {
        return; // No native side (tests).
      }
      if (words.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final seen = prefs.getString(_dateKey) == today
          ? (prefs.getInt(_countKey) ?? 0)
          : 0;
      if (words.length <= seen) return;
      await prefs.setString(_dateKey, today);
      await prefs.setInt(_countKey, words.length);
      if (!navigator.mounted) return;
      HapticFeedback.lightImpact();
      final practise = await showModalBottomSheet<bool>(
        context: navigator.context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) =>
            _TodayWordsSheet(words: words, fresh: words.length - seen),
      );
      if (practise == true) shellTabRequest.value = 1;
    } finally {
      _busy = false;
    }
  }
}

class _TodayWordsSheet extends StatelessWidget {
  const _TodayWordsSheet({required this.words, required this.fresh});

  final List<ShownWord> words;

  /// Words added since the sheet last showed today.
  final int fresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = words.length;
    final shown = words.take(6).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '🎉',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 44),
            ),
            const SizedBox(height: 8),
            Text(
              'You learned $n ${n == 1 ? 'word' : 'words'} today',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              fresh < n
                  ? '$fresh new since you last looked, all from unlocking your phone.'
                  : 'All from just unlocking your phone. Practise them to make them stick.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            for (final w in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: kBrandBlue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Text(
                        kLanguageFlags[w.lang] ?? '🌐',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              w.word,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            MalayalamMeaning(
                              lang: w.lang,
                              word: w.word,
                              maxLines: 1,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            Text(
                              w.meaning,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (n > shown.length)
              Text(
                '+ ${n - shown.length} more',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Practise them'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Nice!'),
            ),
          ],
        ),
      ),
    );
  }
}
