"""Checks the exam question banks in assets/exams/.

Each file is a JSON list of items in the app's ContentItem shape:
  subject (jee|neet|upsc), difficulty (1-3), kind (section label),
  prompt, options (4 distinct strings), answer (0-3), explanation,
  topic ('section:subtopic', section one of the exam's filter codes).

Run: python tool/check_exam_banks.py
"""
import collections
import json
import pathlib
import sys

SECTIONS = {
    'jee': {'physics', 'chemistry', 'maths'},
    'neet': {'physics', 'chemistry', 'botany', 'zoology'},
    'upsc': {'polity', 'history', 'geography', 'economy', 'environment',
             'science', 'culture'},
}
MIN_PER_EXAM = 500

root = pathlib.Path(__file__).resolve().parent.parent / 'assets' / 'exams'
failed = False
for exam, sections in SECTIONS.items():
    path = root / f'{exam}.json'
    items = json.loads(path.read_text(encoding='utf-8'))
    problems = []
    prompts = collections.Counter()
    per_section = collections.Counter()
    per_level = collections.Counter()
    answers = collections.Counter()
    for n, it in enumerate(items):
        where = f'{exam}[{n}]'
        if it.get('subject') != exam:
            problems.append(f'{where}: subject {it.get("subject")!r}')
        if it.get('difficulty') not in (1, 2, 3):
            problems.append(f'{where}: difficulty')
        opts = it.get('options', [])
        if len(opts) != 4 or len(set(opts)) != 4 or not all(o.strip() for o in opts):
            problems.append(f'{where}: options {opts}')
        if it.get('answer') not in (0, 1, 2, 3):
            problems.append(f'{where}: answer')
        if not it.get('prompt', '').strip() or not it.get('explanation', '').strip():
            problems.append(f'{where}: empty prompt/explanation')
        topic = it.get('topic', '')
        section = topic.split(':')[0]
        if section not in sections or ':' not in topic:
            problems.append(f'{where}: topic {topic!r}')
        prompts[it.get('prompt', '').strip().lower()] += 1
        per_section[section] += 1
        per_level[it.get('difficulty')] += 1
        answers[it.get('answer')] += 1
    dupes = [p for p, c in prompts.items() if c > 1]
    for p in dupes:
        problems.append(f'{exam}: duplicate prompt {p[:70]!r}')
    if len(items) < MIN_PER_EXAM:
        problems.append(f'{exam}: only {len(items)} items, need {MIN_PER_EXAM}')
    print(f'{exam}: {len(items)} items | sections {dict(per_section)} | '
          f'levels {dict(sorted(per_level.items()))} | answer slots {dict(sorted(answers.items()))}')
    for p in problems[:40]:
        print('  ' + p)
    failed |= bool(problems)
sys.exit(1 if failed else 0)
