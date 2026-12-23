import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/profile_store.dart';
import '../services/reels.dart' show kExamNames;
import '../services/vocab.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'path_tab.dart';
import 'topics.dart';

/// The light background's sky wash.
const _skyTop = Color(0xFFE8F1FF);
const _skyBottom = Color(0xFFD6E6FF);
const _ink = Color(0xFF1E2028);

const _pscLanguageCode = 'psc_language';

/// The learning path, for revision: Boo teaches new lessons in the chat,
/// and finished ones open here to practise again. The pill on the right
/// picks the language or exam.
class ReviseTab extends StatefulWidget {
  const ReviseTab({super.key, this.service = const WordService()});

  final WordService service;

  @override
  State<ReviseTab> createState() => _ReviseTabState();
}

class _ReviseTabState extends State<ReviseTab> {
  final _store = ProfileStore.instance;

  String get _subject => _store.flowCode ?? _store.language;

  static String _flag(String code) => switch (code) {
    'de' => '🇩🇪',
    'en' => '🇬🇧',
    'hi' => '🇮🇳',
    'fr' => '🇫🇷',
    'es' => '🇪🇸',
    'ja' => '🇯🇵',
    'ko' => '🇰🇷',
    'ar' => '🇸🇦',
    'jee' => '⚛️',
    'neet' => '🩺',
    'upsc' => '🏛️',
    'ssc' => '📝',
    'psc' => '🌴',
    _ => '🌐',
  };

  Future<void> _pick() async {
    final current = _subject;
    final psc = current == 'psc';
    final choices = <(String, String, String, IconData)>[
      for (final t in kTopics) (t.code, t.name, t.subtitle, t.icon),
      for (final t in kExams) (t.code, t.name, t.subtitle, t.icon),
      if (psc)
        (
          _pscLanguageCode,
          _store.pscMalayalam
              ? 'Kerala PSC in English'
              : 'Kerala PSC in Malayalam',
          _store.pscMalayalam
              ? 'Questions are in Malayalam now'
              : 'Questions are in English now',
          Icons.translate_rounded,
        ),
    ];
    final code = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  'What to learn',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final (i, (code, name, subtitle, icon))
                  in choices.indexed) ...[
                if (i == kTopics.length)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'Exams (switches off languages)',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: Icon(icon),
                  title: Text(name),
                  subtitle: Text(subtitle),
                  trailing: code == current
                      ? const Icon(Icons.check_circle, color: kBrandBlue)
                      : null,
                  onTap: () => Navigator.pop(context, code),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (code == null || code == current) return;
    HapticFeedback.selectionClick();
    if (code == _pscLanguageCode) {
      final malayalam = !_store.pscMalayalam;
      await _store.setPscMalayalam(malayalam);
      try {
        await widget.service.update(pscMalayalam: malayalam);
      } catch (_) {
        // Unlock questions follow on the next settings change.
      }
      return;
    }
    if (kExamNames.containsKey(code)) {
      await _store.setFlowCode(code);
      if (!_store.learnsLanguage) {
        try {
          await widget.service.update(unlockExams: _store.exams);
        } catch (_) {
          // Unlock questions follow on the next settings change.
        }
      }
      return;
    }
    // From exam mode, even the current language switches back to languages.
    if (code != _store.language || !_store.learnsLanguage) {
      await _store.setLanguage(code);
      try {
        // A language learner gets words on unlock again, not exam questions.
        await widget.service.update(languages: {code}, unlockExams: const []);
      } catch (_) {
        // Notification languages can still be changed in their own settings.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = View.of(context);
    final top = view.padding.top / view.devicePixelRatio;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Up behind the status bar too; the shell's SafeArea starts below it.
          Positioned(
            top: -top,
            left: 0,
            right: 0,
            bottom: -view.padding.bottom / view.devicePixelRatio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: dark
                    ? null
                    : const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_skyTop, _skyBottom],
                      ),
              ),
            ),
          ),
          Positioned.fill(
            child: ListenableBuilder(
              listenable: _store,
              builder: (context, _) => Column(
                children: [
                  const SizedBox(height: 6),
                  _header(dark),
                  const Expanded(child: PathTab()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(bool dark) {
    final code = _subject;
    final name = kExamNames[code] ?? kLanguageNames[code] ?? code.toUpperCase();
    final ink = dark ? Colors.white : _ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 4),
      child: Row(
        children: [
          Text(
            'Revise',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: ink,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Semantics(
                  button: true,
                  label: 'Change what to learn: $name',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: _pick,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF222430) : Colors.white,
                        borderRadius: BorderRadius.circular(17),
                        boxShadow: dark
                            ? const []
                            : const [
                                BoxShadow(
                                  color: Color(0x142F80FF),
                                  blurRadius: 10,
                                  offset: Offset(0, 3),
                                ),
                              ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _flag(code),
                            style: const TextStyle(fontSize: 15),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: dark ? Colors.white70 : kBrandBlue,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
