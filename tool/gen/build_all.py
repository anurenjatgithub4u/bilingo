"""Rebuilds every generated bank in assets/generated/ and prints how many
days of new reels each subject has at the app's 30-a-day cap.

Run from the repo root:  python tool/gen/build_all.py
"""
import json
import sys

from common import OUT, ROOT, write

import gen_english
import gen_facts
import gen_german
import gen_js
import gen_langs
import gen_psc
import gen_python
import gen_science
import gen_ssc

DAILY = 30


def count(path):
    try:
        return len(json.loads(path.read_text(encoding='utf-8')))
    except FileNotFoundError:
        return 0


def main():
    write('python', gen_python.generate())
    write('javascript', gen_js.generate())
    write('jee', gen_science.generate_jee())
    write('neet', gen_science.generate_neet())
    write('neet_facts', gen_facts.generate_neet())
    write('upsc_facts', gen_facts.generate_upsc())
    write('ssc', gen_ssc.generate())
    write('psc', gen_psc.generate())
    write('en', gen_english.generate())
    write('de', gen_german.generate())
    for lang in gen_langs.LANGS:
        write(lang, gen_langs.generate(lang))

    code_bank = json.loads((ROOT / 'assets' / 'code_bank.json').read_text(encoding='utf-8'))
    words = json.loads((ROOT / 'android' / 'app' / 'src' / 'main' / 'assets' / 'words.json').read_text(encoding='utf-8'))
    exams = {e: count(ROOT / 'assets' / 'exams' / f'{e}.json') for e in ('jee', 'neet', 'upsc')}
    lang_base = {lang: sum(1 for w in words if w.get('lang') == lang) + 60 for lang in ('en', 'de')}  # words + reading sentences
    totals = {
        'English': count(OUT / 'en.json') + lang_base['en'],
        'German': count(OUT / 'de.json') + lang_base['de'],
        **{gen_langs.L.NAMES[l]: count(OUT / f'{l}.json') + sum(1 for w in words if w.get('lang') == l) for l in gen_langs.LANGS},
        'Coding': count(OUT / 'python.json') + count(OUT / 'javascript.json') + len(code_bank),
        'JEE': count(OUT / 'jee.json') + exams['jee'],
        'NEET': count(OUT / 'neet.json') + count(OUT / 'neet_facts.json') + exams['neet'],
        'UPSC': count(OUT / 'upsc_facts.json') + exams['upsc'],
        'SSC': count(OUT / 'ssc.json'),
        'Kerala PSC': count(OUT / 'psc.json'),
    }
    print(f'{"Subject":10} {"Reels":>6} {"Days at " + str(DAILY) + "/day":>16}')
    for name, n in totals.items():
        print(f'{name:10} {n:6} {n // DAILY:16}')
    print(f'{"Maths":10} {"∞":>6} {"never runs out":>16}')


if __name__ == '__main__':
    sys.exit(main())
