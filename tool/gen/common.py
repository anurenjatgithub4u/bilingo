"""Shared helpers for the content generators in tool/gen/.

Every generator returns ContentItem dicts (see lib/services/content_packs.dart):
subject, difficulty (1-3), kind, prompt, options (4, distinct, the right one
first; the app shuffles), answer (0), explanation, topic, and code for code
questions. Answers are computed or verified, never guessed.
"""
import json
import pathlib
import random

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'generated'


def item(subject, difficulty, kind, prompt, right, wrongs, explanation, topic, code=None):
    """One question, or None if it can't have 4 distinct options."""
    right = str(right)
    seen = {right}
    opts = [right]
    for w in wrongs:
        w = str(w)
        if w not in seen and w.strip():
            seen.add(w)
            opts.append(w)
        if len(opts) == 4:
            break
    if len(opts) < 4:
        return None
    out = {
        'subject': subject,
        'difficulty': difficulty,
        'kind': kind,
        'prompt': prompt,
        'options': opts,
        'answer': 0,
        'explanation': explanation,
        'topic': topic,
    }
    if code is not None:
        out['code'] = code
    return out


def dedupe(items):
    """Drops repeats (same prompt and code) and empty slots."""
    seen = set()
    out = []
    for it in items:
        if it is None:
            continue
        key = (it['prompt'].strip().lower(), it.get('code', ''), it['options'][0])
        if key in seen:
            continue
        seen.add(key)
        out.append(it)
    return out


def num(x):
    """A tidy number: whole numbers without .0, others to 4 significant figures."""
    if isinstance(x, int):
        return str(x)
    if abs(x - round(x)) < 1e-9:
        return str(int(round(x)))
    s = f'{x:.4g}'
    if 'e' in s:
        return f'{x:.3e}'
    return s


def near(x, rnd, factors=(0.5, 2, 1.5, 0.75, 1.25, 4, 0.25, 3)):
    """Wrong numeric answers that look plausible next to x."""
    out = []
    for f in factors:
        y = x * f
        out.append(num(round(y) if isinstance(x, int) and float(y).is_integer() else y))
    rnd.shuffle(out)
    return out


def write(name, items):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f'{name}.json').write_text(json.dumps(items, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    return len(items)


def rng(seed):
    return random.Random(seed)
