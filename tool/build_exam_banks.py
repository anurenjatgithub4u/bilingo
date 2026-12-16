"""Builds assets/exams/{jee,neet,upsc}.json from tool/exam_src/*.txt.

Source lines: topic|difficulty|question|correct|wrong|wrong|wrong|explanation
The file name's prefix (before '_') is the exam. Lines starting with '#'
and blank lines are skipped. The correct answer is written first; the app
shuffles options when it shows a reel.

Run: python tool/build_exam_banks.py && python tool/check_exam_banks.py
"""
import json
import pathlib
import sys

LABELS = {
    'physics': 'Physics', 'chemistry': 'Chemistry', 'maths': 'Maths',
    'botany': 'Botany', 'zoology': 'Zoology', 'polity': 'Polity',
    'history': 'History', 'geography': 'Geography', 'economy': 'Economy',
    'environment': 'Environment', 'science': 'Science & Tech',
    'culture': 'Art & Culture',
}

here = pathlib.Path(__file__).resolve().parent
banks = {'jee': [], 'neet': [], 'upsc': []}
bad = 0
for src in sorted((here / 'exam_src').glob('*.txt')):
    exam = src.stem.split('_')[0]
    for n, line in enumerate(src.read_text(encoding='utf-8').splitlines(), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        parts = [p.strip() for p in line.split('|')]
        if len(parts) != 8:
            print(f'{src.name}:{n}: {len(parts)} fields')
            bad += 1
            continue
        topic, level, q, right, w1, w2, w3, why = parts
        banks[exam].append({
            'subject': exam,
            'difficulty': int(level),
            'kind': LABELS[topic.split(':')[0]],
            'prompt': q,
            'options': [right, w1, w2, w3],
            'answer': 0,
            'explanation': why,
            'topic': topic,
        })

out = here.parent / 'assets' / 'exams'
out.mkdir(parents=True, exist_ok=True)
for exam, items in banks.items():
    (out / f'{exam}.json').write_text(
        json.dumps(items, ensure_ascii=False, indent=0), encoding='utf-8')
    print(f'{exam}: {len(items)}')
sys.exit(1 if bad else 0)
