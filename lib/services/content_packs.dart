import 'dart:convert';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One checked question from the bundled coding bank or a downloaded pack.
class ContentItem {
  const ContentItem({
    required this.subject,
    required this.difficulty,
    required this.kind,
    required this.prompt,
    this.code,
    this.options = const [],
    this.answer = 0,
    this.explanation = '',
    this.lines = const [],
    this.topic,
    this.kindMl,
    this.promptMl,
    this.optionsMl = const [],
    this.explanationMl,
  });

  /// 'en', 'de', 'python' or 'javascript'.
  final String subject;

  /// 1 beginner, 2 intermediate, 3 advanced.
  final int difficulty;

  /// Label over the question, such as "What does this print?". [lines] being
  /// set makes it an order-the-lines puzzle instead of a choice.
  final String kind;
  final String prompt;
  final String? code;
  final List<String> options;
  final int answer;
  final String explanation;

  /// The lines of a program in the right order, for order-the-lines.
  final List<String> lines;

  /// What it's about, such as 'travel', for matching a learner's taste.
  final String? topic;

  /// Malayalam text for Kerala PSC questions; [optionsMl] is in the same
  /// order as [options]. Empty or null when there is none.
  final String? kindMl;
  final String? promptMl;
  final List<String> optionsMl;
  final String? explanationMl;

  bool get hasMalayalam =>
      promptMl != null && optionsMl.length == options.length;

  bool get isOrder => lines.isNotEmpty;

  /// Null for anything malformed, so a bad item can never crash the feed.
  static ContentItem? tryParse(Map<String, dynamic> j) {
    try {
      final options = ((j['options'] as List?) ?? const []).cast<String>();
      final lines = ((j['lines'] as List?) ?? const []).cast<String>();
      final answer = (j['answer'] as num?)?.toInt() ?? 0;
      final difficulty = (j['difficulty'] as num).toInt();
      final item = ContentItem(
        subject: j['subject'] as String,
        difficulty: difficulty,
        kind: j['kind'] as String,
        prompt: j['prompt'] as String,
        code: j['code'] as String?,
        options: options,
        answer: answer,
        explanation: (j['explanation'] as String?) ?? '',
        lines: lines,
        topic: j['topic'] as String?,
        kindMl: j['kind_ml'] as String?,
        promptMl: j['prompt_ml'] as String?,
        optionsMl: ((j['options_ml'] as List?) ?? const []).cast<String>(),
        explanationMl: j['explanation_ml'] as String?,
      );
      if (difficulty < 1 || difficulty > 3) return null;
      if (lines.isNotEmpty) return lines.length >= 3 ? item : null;
      final valid =
          options.length >= 2 &&
          options.length <= 4 &&
          options.toSet().length == options.length &&
          answer >= 0 &&
          answer < options.length;
      return valid ? item : null;
    } catch (_) {
      return null;
    }
  }

  Map<String, Object?> toJson() => {
    'subject': subject,
    'difficulty': difficulty,
    'kind': kind,
    'prompt': prompt,
    if (code != null) 'code': code,
    if (options.isNotEmpty) 'options': options,
    'answer': answer,
    'explanation': explanation,
    if (lines.isNotEmpty) 'lines': lines,
    if (topic != null) 'topic': topic,
    if (kindMl != null) 'kind_ml': kindMl,
    if (promptMl != null) 'prompt_ml': promptMl,
    if (optionsMl.isNotEmpty) 'options_ml': optionsMl,
    if (explanationMl != null) 'explanation_ml': explanationMl,
  };
}

/// Questions beyond the fixed word list: the coding bank shipped in the app
/// plus packs generated on the server and published to Firestore
/// (`contentPacks`). Phones only ever read packs; they never call OpenAI.
class ContentPacks {
  ContentPacks._();

  static final ContentPacks instance = ContentPacks._();

  static const _itemsKey = 'content_pack_items';
  static const _syncedKey = 'content_pack_synced';

  /// Newest kept per subject, so storage stays small.
  static const _limit = 1500;

  final _downloaded = <String, List<ContentItem>>{};
  Future<void>? _readingDownloaded;

  /// The generated banks (100 days of reels per subject, see tool/gen/).
  static const generatedBanks = [
    'en',
    'de',
    'fr',
    'es',
    'hi',
    'ja',
    'ko',
    'ar',
    'python',
    'javascript',
    'jee',
    'neet',
    'neet_facts',
    'upsc_facts',
    'ssc',
    'psc',
  ];

  /// The coding bank and the exam-prep banks, one file per exam.
  static const _exams = ['jee', 'neet', 'upsc'];

  /// Every bundled bank file, in the order [itemsFor] lists their items.
  static final _allFiles = [
    for (final name in generatedBanks) 'assets/generated/$name.json',
    'assets/code_bank.json',
    for (final exam in _exams) 'assets/exams/$exam.json',
  ];

  /// Bank files read so far, by asset path. A file is read the first time a
  /// subject needs it, on a background isolate: all of them together are
  /// 4 MB, which took memory and time a low-end phone does not have to spare
  /// for subjects the learner never opens.
  final _files = <String, List<ContentItem>>{};
  final _reading = <String, Future<void>>{};

  /// Reads every bank and the downloaded packs again.
  Future<void> load() async {
    _downloaded.clear();
    _readingDownloaded = null;
    _files.clear();
    _reading.clear();
    await ensureLoaded();
  }

  /// Reads the banks [subject] needs (every bank when null), plus the
  /// downloaded packs, if not read yet.
  Future<void> ensureLoaded([String? subject]) async {
    final files = subject == null ? _allFiles : _filesFor(subject);
    await Future.wait([
      _readingDownloaded ??= _readDownloaded(),
      for (final f in files) _reading[f] ??= _readFile(f),
    ]);
  }

  /// The bank files that can hold questions for [subject].
  static List<String> _filesFor(String subject) {
    final subjects = subject == 'coding'
        ? const {'coding', 'python', 'javascript'}
        : {subject};
    return [
      for (final name in generatedBanks)
        if (subjects.any((s) => name == s || name.startsWith('${s}_')))
          'assets/generated/$name.json',
      if (subjects.any(
        (s) => s == 'coding' || s == 'python' || s == 'javascript',
      ))
        'assets/code_bank.json',
      for (final exam in _exams)
        if (subjects.contains(exam)) 'assets/exams/$exam.json',
    ];
  }

  Future<void> _readFile(String path) async {
    try {
      // Not loadString: for large files that uses a background isolate anyway.
      final data = await rootBundle.load(path);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      _files[path] = await _inBackground(_parseBank, bytes);
    } catch (e) {
      debugPrint('ContentPacks: no bank $path: $e');
      _files[path] = const [];
    }
  }

  Future<void> _readDownloaded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_itemsKey);
      if (raw != null) _store(await _inBackground(_parseItems, raw));
    } catch (_) {
      // Unreadable: they download again.
    }
  }

  /// Widget tests run on a fake clock where background isolates never
  /// finish, so they work here instead.
  static Future<R> _inBackground<M, R>(R Function(M) work, M input) async =>
      Platform.environment.containsKey('FLUTTER_TEST')
      ? work(input)
      : await compute(work, input);

  /// Adds items, dropping the oldest over the limit.
  void _store(Iterable<ContentItem> items) {
    for (final item in items) {
      final list = _downloaded.putIfAbsent(item.subject, () => []);
      list.add(item);
      if (list.length > _limit) list.removeAt(0);
    }
  }

  /// Everything available for [subject], from the banks read so far (see
  /// [ensureLoaded]).
  List<ContentItem> itemsFor(String subject) {
    bool fits(ContentItem i) => subject == 'coding'
        ? (i.subject == 'python' ||
              i.subject == 'javascript' ||
              i.subject == 'coding')
        : i.subject == subject;
    return [
      for (final f in _allFiles) ...?_files[f]?.where(fits),
      ...?_downloaded[subject],
      if (subject == 'coding') ...?_downloaded['javascript'],
      if (subject == 'coding') ...?_downloaded['python'],
    ];
  }

  /// Fetches packs published since the last sync. Quietly does nothing
  /// without Firebase or a connection; the feed never waits for this.
  Future<void> sync() async {
    if (Firebase.apps.isEmpty) return;
    try {
      // New packs are saved together with the earlier ones, so read those first.
      await (_readingDownloaded ??= _readDownloaded());
      final prefs = await SharedPreferences.getInstance();
      final since = prefs.getInt(_syncedKey) ?? 0;
      final snap = await FirebaseFirestore.instance
          .collection('contentPacks')
          .where('createdAt', isGreaterThan: since)
          .orderBy('createdAt')
          .limit(40)
          .get();
      if (snap.docs.isEmpty) return;
      var newest = since;
      for (final doc in snap.docs) {
        final data = doc.data();
        _store(_parseList((data['items'] as List?) ?? const []));
        newest = (data['createdAt'] as num).toInt();
      }
      await prefs.setInt(_syncedKey, newest);
      await prefs.setString(
        _itemsKey,
        jsonEncode([
          for (final list in _downloaded.values)
            for (final item in list) item.toJson(),
        ]),
      );
    } catch (e) {
      debugPrint('ContentPacks: could not sync: $e');
    }
  }
}

/// Decodes a bank file into items (runs on a background isolate).
List<ContentItem> _parseBank(Uint8List bytes) =>
    _parseItems(utf8.decode(bytes));

/// Decodes a JSON list of items, dropping malformed ones.
List<ContentItem> _parseItems(String json) =>
    _parseList(jsonDecode(json) as List);

List<ContentItem> _parseList(List<dynamic> raw) => [
  for (final j in raw)
    ?ContentItem.tryParse((j as Map).cast<String, dynamic>()),
];
