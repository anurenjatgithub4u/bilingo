"""Reels for French, Spanish, Hindi, Japanese, Korean and Arabic from lang_data.py
(and, for Hindi, the words already in words.json): word to meaning, meaning to
word, numbers both ways and everyday phrases both ways.

add_words() merges the new languages' words into the app's words.json, the seed
for word notifications and the learning path.
"""
import json
import re

from common import ROOT, dedupe, item, rng
import lang_data as L

WORDS_JSON = ROOT / 'android' / 'app' / 'src' / 'main' / 'assets' / 'words.json'
LANGS = ['fr', 'es', 'hi', 'ja', 'ko', 'ar']


def _show(word, rom):
    """How a word appears in a card: the script, then its romanisation."""
    return f'{word} ({rom})' if rom else word


def _strip(meaning):
    return meaning.rstrip('.')


def vocab(lang):
    """[{word, roman, meaning, level, topic}] for [lang]."""
    if lang != 'hi':
        return L.words(lang)
    out = []
    for w in json.loads(WORDS_JSON.read_text(encoding='utf-8')):
        if w['lang'] != 'hi':
            continue
        m = re.match(r'\(([^)]*)\)\s*(.*)', w['meaning'])
        rom, meaning = (m.group(1), m.group(2)) if m else ('', w['meaning'])
        out.append({'word': w['word'], 'roman': rom, 'meaning': _strip(meaning), 'level': w.get('level', 2), 'topic': 'vocab'})
    return out


def generate(lang):
    name = L.NAMES[lang]
    r = rng(sum(map(ord, lang)) * 31 + 17)
    words = vocab(lang)
    items = []
    for w in words:
        same = [o for o in words if o['meaning'] != w['meaning'] and o['word'] != w['word']]
        near = [o for o in same if o['level'] == w['level']] or same
        r.shuffle(near)
        shown = _show(w['word'], w['roman'])
        items.append(item(lang, w['level'], 'Vocabulary', f'What does “{shown}” mean?',
                          _strip(w['meaning']), [_strip(o['meaning']) for o in near],
                          f'{shown} = {_strip(w["meaning"])}.', f'vocab:{w["topic"]}'))
        r.shuffle(near)
        items.append(item(lang, w['level'], 'Vocabulary', f'How do you say “{_strip(w["meaning"])}” in {name}?',
                          shown, [_show(o['word'], o['roman']) for o in near],
                          f'“{_strip(w["meaning"])}” = {shown}.', f'vocab:{w["topic"]}'))
    nums = L.numbers(lang)
    for n, word, rom in nums:
        others = [x for x in nums if x[0] != n]
        r.shuffle(others)
        level = 1 if n <= 12 else 2
        shown = _show(word, rom)
        items.append(item(lang, level, 'Numbers', f'How do you write {n} in {name}?', shown,
                          [_show(o[1], o[2]) for o in others], f'{n} = {shown}.', 'numbers:writing'))
        r.shuffle(others)
        items.append(item(lang, level, 'Numbers', f'What number is “{shown}”?', str(n),
                          [str(o[0]) for o in others], f'{shown} = {n}.', 'numbers:reading'))
    phr = L.phrases(lang)
    for p, rom, meaning in phr:
        others = [x for x in phr if x[0] != p]
        r.shuffle(others)
        shown = _show(p, rom)
        items.append(item(lang, 2, 'Phrases', f'What does “{shown}” mean?', meaning,
                          [o[2] for o in others], f'{shown} = {meaning}', 'phrases'))
        r.shuffle(others)
        items.append(item(lang, 2, 'Phrases', f'How do you say “{meaning}” in {name}?', shown,
                          [_show(o[0], o[1]) for o in others], f'“{meaning}” = {shown}', 'phrases'))
    return dedupe(items)


def add_words():
    """Adds the new languages' words to words.json (Hindi is already there). Returns how many were added."""
    data = json.loads(WORDS_JSON.read_text(encoding='utf-8'))
    have = {(w['lang'], w['word']) for w in data}
    added = 0
    for lang in LANGS:
        if lang == 'hi':
            continue
        for w in L.words(lang):
            if (lang, w['word']) in have:
                continue
            meaning = w['meaning'] if w['meaning'].endswith(('.', '!', '?', ')', '"')) else w['meaning'] + '.'
            if w['roman']:
                meaning = f'({w["roman"]}) {meaning}'
            data.append({'lang': lang, 'word': w['word'], 'meaning': meaning, 'level': w['level']})
            added += 1
    WORDS_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    return added
