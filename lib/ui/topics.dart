import 'package:flutter/material.dart';

class Topic {
  const Topic(this.code, this.name, this.subtitle, this.icon);

  /// Stable id stored in preferences; language codes match Languages.kt and words.json.
  final String code;
  final String name;
  final String subtitle;
  final IconData icon;
}

const kTopics = [
  Topic('en', 'English', 'Vocabulary & grammar', Icons.translate),
  Topic('de', 'German', 'Wörter & Sätze', Icons.language),
  Topic('fr', 'French', 'Mots & phrases', Icons.local_cafe_outlined),
  Topic('es', 'Spanish', 'Palabras y frases', Icons.wb_sunny_outlined),
  Topic('hi', 'Hindi', 'शब्द और वाक्य', Icons.auto_stories_outlined),
  Topic('ja', 'Japanese', '言葉とフレーズ', Icons.temple_buddhist_outlined),
  Topic('ko', 'Korean', '단어와 표현', Icons.music_note_outlined),
  Topic('ar', 'Arabic', 'كلمات وعبارات', Icons.mosque_outlined),
];

/// Flags for the learnable languages, by code.
const kLanguageFlags = {
  'en': '🇬🇧',
  'de': '🇩🇪',
  'fr': '🇫🇷',
  'es': '🇪🇸',
  'hi': '🇮🇳',
  'ja': '🇯🇵',
  'ko': '🇰🇷',
  'ar': '🇸🇦',
};

const kWordLanguageCodes = {'en', 'de', 'fr', 'es', 'hi', 'ja', 'ko', 'ar'};

/// Stored in [ProfileStore.topics] when the learner wants maths practice.
const kMathsCode = 'math';

/// Retired subject: coding practice.
const kCodingCode = 'coding';

/// Competitive exams; picking it then asks which ones ([kExams]).
const kExamsCode = 'exams';

/// Everything a learner can pick in onboarding's Languages list. Maths and
/// coding were retired; their codes stay for old installs.
const kSubjects = kTopics;

/// Competitive exams, picked under onboarding's Exams list or from the feed.
const kExams = [
  Topic(
    'psc',
    'Kerala PSC',
    'Kerala · Renaissance · India · Maths',
    Icons.account_balance_rounded,
  ),
  Topic('ssc', 'SSC', 'Quant · Reasoning · English · GK', Icons.badge_outlined),
  Topic(
    'upsc',
    'UPSC',
    'Polity · History · Geography',
    Icons.account_balance_outlined,
  ),
  Topic(
    'neet',
    'NEET',
    'Biology · Chemistry · Physics',
    Icons.biotech_outlined,
  ),
  Topic('jee', 'JEE', 'Physics · Chemistry · Maths', Icons.functions_rounded),
];

/// Codes of [kExams].
const kExamCodes = {'psc', 'ssc', 'upsc', 'neet', 'jee'};
