import 'package:flutter/material.dart';

import '../services/malayalam_meanings.dart';

/// The Malayalam meaning of an English word, under or beside its English
/// meaning. Shows nothing when Malayalam meanings are off or the word has none.
class MalayalamMeaning extends StatelessWidget {
  const MalayalamMeaning({
    super.key,
    required this.lang,
    required this.word,
    this.style,
    this.maxLines = 2,
    this.padding = EdgeInsets.zero,
  });

  final String lang;

  /// The word as stored (without a German article or display spelling).
  final String word;
  final TextStyle? style;
  final int maxLines;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: MalayalamMeanings.instance.changes,
    builder: (context, _) {
      final meaning = MalayalamMeanings.instance.shownFor(lang, word);
      if (meaning == null) return const SizedBox.shrink();
      return Padding(
        padding: padding,
        child: Text(
          meaning,
          locale: const Locale('ml'),
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      );
    },
  );
}
