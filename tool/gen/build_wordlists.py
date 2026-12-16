"""Grows each language's unlock-word list to 5,000 words, graded Easy / Medium / Hard.

Sources (credited in the app's About screen):
  * Word frequency: wordfreq (Robyn Speer), data CC BY-SA 4.0.
  * Meanings and romanisation: Wiktionary via kaikki.org extracts (CC BY-SA 4.0 / GFDL).
  * English meanings: Princeton WordNet 3.0 (WordNet licence).

Words already in words.json (hand-written, with examples) are kept as they are and
count towards the 5,000. New words are added in frequency order; their level comes
from that rank: Easy 1-1500, Medium 1501-3500, Hard 3501-5000.

Usage (from the repo root):
  python tool/gen/build_wordlists.py <kaikki-dir> [lang ...]
<kaikki-dir> holds kaikki.org-dictionary-<Language>.jsonl.gz files, named <Language>.jsonl.gz.
"""
import gzip
import json
import pathlib
import re
import sys

from wordfreq import top_n_list

ROOT = pathlib.Path(__file__).resolve().parents[2]
WORDS_JSON = ROOT / 'android' / 'app' / 'src' / 'main' / 'assets' / 'words.json'
TARGET, EASY, MEDIUM = 5000, 1500, 3500
LANGS = {'en': 'English', 'de': 'German', 'fr': 'French', 'es': 'Spanish',
         'hi': 'Hindi', 'ja': 'Japanese', 'ko': 'Korean', 'ar': 'Arabic'}
ROMANISED = {'hi', 'ja', 'ko', 'ar'}
SKIP_POS = {'name', 'prefix', 'suffix', 'infix', 'interfix', 'affix', 'circumfix', 'symbol',
            'character', 'punct', 'romanization', 'abbrev', 'phrase', 'proverb'}
BAD_TAGS = {'vulgar', 'offensive', 'derogatory', 'slur', 'obscene', 'ethnic', 'pejorative'}
# English has no tags from WordNet: a short list of words never to show.
EN_BLOCK = set("""fuck fucking fucked shit bitch bastard damn dick cock pussy cunt ass asshole whore slut piss
crap nigga nigger fag faggot retard sex sexy porn penis vagina boobs tits rape kill
bullshit shitty goddamn cum pee anal randy dope bunny mistress bra sperm urine max lynch""".split())
SCRIPT = {
    'hi': re.compile(r'^[ऀ-ॿ]+$'),
    'ja': re.compile(r'^[぀-ヿ一-鿿々ー]+$'),
    'ko': re.compile(r'^[가-힣]+$'),
    'ar': re.compile(r'^[؀-ۿ]+$'),
}
LATIN = re.compile(r"^[a-zà-öø-ÿœæß]+$", re.I)


def candidates(lang, n=None):
    # Arabic's list is full of prefixed forms (and-, the-, for-), so it needs a deeper pool.
    n = n or (100000 if lang == 'ar' else 30000)
    out, seen = [], set()
    for w in top_n_list(lang, n):
        if w in seen or any(c.isdigit() for c in w):
            continue
        seen.add(w)
        if lang in SCRIPT:
            if not SCRIPT[lang].match(w):
                continue
            # One-syllable Korean and lone kana are mostly grammar pieces.
            if lang == 'ko' and len(w) < 2:
                continue
            if lang == 'ja' and len(w) < 2 and not re.match(r'[一-鿿]', w):
                continue
        elif not LATIN.match(w) or len(w) < 2:
            continue
        out.append(w)
    return out


def clean_gloss(g):
    g = re.sub(r'\s+', ' ', g).strip()
    # Drop quotation credits ("; - Samuel Johnson") and empty clauses.
    g = re.split(r';\s*;|;\s*-\s', g)[0]
    g = re.sub(r'^\((?:plural|often plural|usually plural|informal|formal|colloquial)\)\s*', '', g, flags=re.I)
    g = g.strip().rstrip(';:,')
    if len(g) > 110:
        g = g[:110].rsplit(' ', 1)[0].rstrip(',;:') + '…'
    if g and g[0].islower():
        g = g[0].upper() + g[1:]
    if g and g[-1] not in '.!?…)':
        g += '.'
    return g


def is_form_of(sense):
    tags = set(sense.get('tags', []))
    return bool(sense.get('form_of') or sense.get('alt_of') or tags & {'form-of', 'alt-of', 'misspelling'})


def romanisation(entry):
    for f in entry.get('forms', []):
        if 'romanization' in f.get('tags', []) and f.get('form'):
            return f['form']
    for s in entry.get('sounds', []):
        if s.get('roman'):
            return s['roman']
    return ''


# Words that are mostly grammar: if a word has any entry like this, it is skipped
# (its everyday use is the grammar, and another entry's meaning would mislead).
FUNC_POS = {'particle', 'postp', 'prep', 'conj', 'det', 'article', 'pron', 'contraction', 'adnominal', 'classifier', 'counter'}
POS_RANK = {'noun': 0, 'verb': 1, 'adj': 2, 'adv': 3, 'num': 4, 'intj': 5}
META = re.compile(
    r'^(see |feminine of|masculine of|plural of|singular of|alternative|romanization|abbreviation|'
    r'initialism|acronym|the name of|name of the|used to|indicates|marks |denotes |'
    r'obsolete|archaic|clipping of|short for|synonym of|form of|'
    r'[a-z][;.]?$|'  # a bare letter
    r'(adverbial|continuative|conjunctive|attributive|imperative|verbal noun|past|present|'
    r'participle|stem|inflection)\b[^.]*\bof\b)',
    re.I,
)


def kaikki_meanings(path, lang, wanted):
    """word (as in `wanted`, lower-cased) -> (headword, gloss, roman) from a kaikki extract."""
    entries = {}
    with gzip.open(path, 'rt', encoding='utf-8') as fh:
        for line in fh:
            e = json.loads(line)
            if e.get('lang_code') != lang:
                continue
            head = e.get('word', '')
            key = head.lower()
            if key not in wanted:
                continue
            pos = e.get('pos', '')
            if pos in FUNC_POS:
                entries.setdefault(key, []).append(None)
                continue
            if pos in SKIP_POS:
                continue
            senses = e.get('senses', [])
            # An inflected form of another word (est = is, puede = can): skip the word.
            if any(is_form_of(x) for x in senses):
                entries.setdefault(key, []).append(None)
                continue
            for sense in senses:
                if set(sense.get('tags', [])) & BAD_TAGS:
                    continue
                gl = (sense.get('glosses') or [''])[0].strip()
                if not gl or META.match(gl):
                    continue
                entries.setdefault(key, []).append((head, pos, clean_gloss(gl), romanisation(e)))
                break
    found = {}
    for key, options in entries.items():
        if None in options:
            continue  # a grammar word or an inflected form
        # Wiktionary lists the main meaning first: keep its order. German
        # prefers the capitalised noun (Haus) over a lower-case homograph.
        if lang == 'de':
            options.sort(key=lambda o: not o[0][:1].isupper())
        head, _, gloss, roman = options[0]
        found[key] = (head, gloss, roman)
    return found


def wordnet_meanings(wanted):
    from nltk.corpus import stopwords, wordnet as wn
    stop = set(stopwords.words('english'))
    found = {}
    for w in wanted:
        # Grammar words (the, in, not) have nothing to teach in a notification.
        if w in EN_BLOCK or w in stop:
            continue
        # Inflected forms (went, times, checked) give way to their base word.
        if any((base := wn.morphy(w, p)) and base != w for p in (wn.VERB, wn.NOUN)):
            continue
        # Only senses where the word is itself the headword: "went" is not a lemma.
        syns = [s for s in wn.synsets(w) if w in {l.name().lower() for l in s.lemmas()}]
        if not syns:
            continue
        # The sense people use most (WordNet's corpus counts), not merely the first listed.
        s = max(syns, key=lambda x: sum(l.count() for l in x.lemmas() if l.name().lower() == w))
        names = [l.name() for l in s.lemmas() if l.name().lower() == w]
        # Proper nouns (David, London) have capitalised lemmas: skip.
        if names and all(n[:1].isupper() for n in names):
            continue
        found[w] = (w, clean_gloss(s.definition()), '')
    return found


def build(lang, kaikki_dir):
    data = json.loads(WORDS_JSON.read_text(encoding='utf-8'))
    have = {x['word'].lower() for x in data if x['lang'] == lang}
    cands = [w for w in candidates(lang) if w not in have]
    wanted = set(cands)
    if lang == 'en':
        meanings = wordnet_meanings(wanted)
    else:
        meanings = kaikki_meanings(pathlib.Path(kaikki_dir) / f'{LANGS[lang]}.jsonl.gz', lang, wanted)
    need = TARGET - len(have)
    added, used = [], set()
    for w in cands:
        if len(added) >= need:
            break
        m = meanings.get(w)
        if not m or m[0].lower() in used:
            continue
        head, gloss, roman = m
        used.add(head.lower())
        if lang in ROMANISED:
            if not roman:
                continue
            gloss = f'({roman}) {gloss}'
        added.append({'lang': lang, 'word': head, 'meaning': gloss, 'src': 'wordnet' if lang == 'en' else 'wiktionary'})
    # Levels by rank across the whole list: the hand-written words fill their
    # own levels, new words take the rank they came in at.
    for i, x in enumerate(added):
        rank = len(have) + i + 1
        x['level'] = 1 if rank <= EASY else 2 if rank <= MEDIUM else 3
    # Key order like the hand-written rows: lang, word, meaning, level, src.
    added = [{'lang': x['lang'], 'word': x['word'], 'meaning': x['meaning'], 'level': x['level'], 'src': x['src']} for x in added]
    data.extend(added)
    WORDS_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    return len(have), len(added)


if __name__ == '__main__':
    kd = sys.argv[1]
    for lang in sys.argv[2:] or list(LANGS):
        before, added = build(lang, kd)
        print(f'{lang}: kept {before}, added {added}, total {before + added}')
