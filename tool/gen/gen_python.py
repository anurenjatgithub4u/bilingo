"""Python "What does this print?" reels, verified by running every snippet.

Each family builds a short program from random values. The right answer is
the program's real output; wrong answers are the real outputs of the same
program with other values, so they look just as plausible.
"""
import contextlib
import io

from common import dedupe, item, rng

SUBJECT = 'python'


class _TooLong(Exception):
    pass


def run(code, max_lines=5000):
    """The program's printed output (trailing spaces trimmed), 'Error', or
    None for a program that runs too long (a mutant stuck in a loop)."""
    import sys
    buf = io.StringIO()
    steps = [0]

    def tracer(frame, event, arg):
        if event == 'line':
            steps[0] += 1
            if steps[0] > max_lines:
                raise _TooLong()
        return tracer

    try:
        sys.settrace(tracer)
        with contextlib.redirect_stdout(buf):
            exec(code, {'__builtins__': __builtins__}, {})
    except _TooLong:
        return None
    except Exception:
        return 'Error'
    finally:
        sys.settrace(None)
    return buf.getvalue().rstrip()


WORDS = ['python', 'reels', 'coding', 'bilingo', 'ghost', 'learn', 'level', 'stream',
         'banana', 'galaxy', 'rocket', 'planet', 'binary', 'syntax', 'kernel', 'module']
NAMES = ['ana', 'ben', 'cara', 'dev', 'eli', 'farah', 'gus', 'hana', 'ivan', 'jo']


def fam_arith(r):
    a, b, c = r.randint(2, 12), r.randint(1, 9), r.randint(2, 5)
    op = r.choice(['+=', '-=', '*='])
    return 1, f'x = {a}\nx {op} {b}\nx *= {c}\nprint(x)', 'variables'


def fam_divmod(r):
    a, b = r.randint(10, 60), r.randint(2, 9)
    return 1, f'print({a} // {b}, {a} % {b})', 'operators'


def fam_power(r):
    a, b = r.randint(2, 5), r.randint(2, 4)
    return 1, f'print({a} ** {b} - {a} * {b})', 'operators'


def fam_repeat(r):
    s = r.choice(['ab', 'hi', 'xo', 'na', '-', '*'])
    return 1, f'print("{s}" * {r.randint(2, 4)})', 'strings'


def fam_slice(r):
    w = r.choice(WORDS)
    i = r.randint(0, 2)
    j = r.randint(i + 1, len(w))
    return 2, f's = "{w}"\nprint(s[{i}:{j}])', 'strings'


def fam_negindex(r):
    w = r.choice(WORDS)
    return 1, f's = "{w}"\nprint(s[-{r.randint(1, 3)}])', 'strings'


def fam_step(r):
    w = r.choice(WORDS)
    return 2, f'print("{w}"[::{r.choice([2, 3, -1, -2])}])', 'strings'


def fam_methods(r):
    w = r.choice(WORDS)
    m = r.choice([f'"{w}".upper()', f'"{w}".count("{w[1]}")', f'"{w}".find("{w[2]}")',
                  f'"{w}".replace("{w[0]}", "_")', f'"{w}".capitalize()', f'len("{w}")',
                  f'"{w}".startswith("{w[:2]}")', f'"  {w}  ".strip()'])
    return 1, f'print({m})', 'strings'


def fam_split_join(r):
    ws = r.sample(WORDS, 3)
    sep = r.choice(['-', ', ', '+', ''])
    return 2, f'parts = "{" ".join(ws)}".split()\nprint("{sep}".join(parts[::-1]))', 'strings'


def fam_append(r):
    a = r.sample(range(1, 9), 3)
    b = r.randint(10, 20)
    op = r.choice([f'nums.append({b})', f'nums.extend([{b}, {b + 1}])', f'nums.insert(0, {b})', 'nums.pop()'])
    return 1, f'nums = {a}\n{op}\nprint(len(nums), nums[0])', 'lists'


def fam_comp(r):
    n, k = r.randint(5, 10), r.randint(2, 3)
    expr = r.choice(['x * x', 'x + 1', 'x * 2', '-x'])
    return 2, f'print([{expr} for x in range({n}) if x % {k} == 0])', 'lists'


def fam_sum_range(r):
    a, b, s = r.randint(0, 3), r.randint(6, 15), r.randint(1, 3)
    return 1, f'total = 0\nfor i in range({a}, {b}, {s}):\n    total += i\nprint(total)', 'loops'


def fam_while(r):
    n, d = r.randint(20, 100), r.randint(2, 3)
    return 2, f'n = {n}\nsteps = 0\nwhile n > 1:\n    n //= {d}\n    steps += 1\nprint(steps)', 'loops'


def fam_branch(r):
    x = r.randint(-5, 25)
    a, b = r.randint(0, 10), r.randint(11, 20)
    return 1, (f'x = {x}\nif x < {a}:\n    print("low")\nelif x < {b}:\n    print("mid")\n'
               f'else:\n    print("high")'), 'conditions'


def fam_dict_get(r):
    keys = r.sample(NAMES, 3)
    vals = [r.randint(1, 9) for _ in keys]
    d = ', '.join(f'"{k}": {v}' for k, v in zip(keys, vals))
    q = r.choice(keys + [r.choice(NAMES)])
    return 1, f'ages = {{{d}}}\nprint(ages.get("{q}", 0))', 'dicts'


def fam_dict_loop(r):
    keys = r.sample(NAMES, 3)
    vals = [r.randint(1, 9) for _ in keys]
    d = ', '.join(f'"{k}": {v}' for k, v in zip(keys, vals))
    return 2, f'score = {{{d}}}\nbest = max(score, key=score.get)\nprint(best, score[best])', 'dicts'


def fam_set(r):
    xs = [r.randint(1, 6) for _ in range(r.randint(5, 8))]
    return 1, f'print(len(set({xs})))', 'sets'


def fam_set_ops(r):
    a = set(r.sample(range(1, 9), 4))
    b = set(r.sample(range(1, 9), 4))
    op = r.choice(['&', '|', '-'])
    return 3, f'a = {sorted(a)}\nb = {sorted(b)}\nprint(sorted(set(a) {op} set(b)))', 'sets'


def fam_default_arg(r):
    k, x = r.randint(2, 5), r.randint(1, 9)
    call = r.choice([f'f({x})', f'f({x}, {k + 1})', f'f(b={k}, a={x})'])
    return 2, f'def f(a, b={k}):\n    return a * b\n\nprint({call})', 'functions'


def fam_recursion(r):
    n = r.randint(3, 6)
    body = r.choice([
        ('def f(n):\n    if n <= 1:\n        return 1\n    return n * f(n - 1)', 3),
        ('def f(n):\n    if n < 2:\n        return n\n    return f(n - 1) + f(n - 2)', 3),
        ('def f(n):\n    if n == 0:\n        return 0\n    return n + f(n - 1)', 2),
    ])
    return body[1], f'{body[0]}\n\nprint(f({n}))', 'recursion'


def fam_swap(r):
    a, b = r.randint(1, 9), r.randint(10, 19)
    return 1, f'a, b = {a}, {b}\na, b = b, a + b\nprint(a, b)', 'variables'


def fam_sort(r):
    ws = r.sample(WORDS, 4)
    how = r.choice(['sorted(words)', 'sorted(words, key=len)', 'sorted(words, reverse=True)',
                    'sorted(words, key=lambda w: w[-1])'])
    return 2, f'words = {ws}\nprint({how}[0])', 'lists'


def fam_minmax(r):
    xs = r.sample(range(-9, 30), 5)
    f = r.choice(['max(xs) - min(xs)', 'sum(xs)', 'sum(xs) // len(xs)', 'sorted(xs)[2]'])
    return 1, f'xs = {xs}\nprint({f})', 'lists'


def fam_bool(r):
    a, b, c = r.randint(0, 9), r.randint(0, 9), r.randint(0, 9)
    op = r.choice(['and', 'or'])
    return 1, f'print({a} > {b} {op} {c} == {c % 3 * 3})', 'conditions'


def fam_chain(r):
    a, b, c = sorted(r.sample(range(0, 20), 3))
    if r.random() < 0.5:
        a, c = c, a
    return 2, f'x = {b}\nprint({a} < x < {c})', 'conditions'


def fam_enumerate(r):
    ws = r.sample(WORDS, 3)
    start = r.choice([0, 1])
    return 2, f'for i, w in enumerate({ws}, start={start}):\n    last = f"{{i}}:{{w[0]}}"\nprint(last)', 'loops'


def fam_zip(r):
    a = r.sample(range(1, 9), 3)
    b = r.sample(range(1, 9), 3)
    return 2, f'print([x * y for x, y in zip({a}, {b})])', 'loops'


def fam_alias(r):
    a = r.sample(range(1, 9), 2)
    v = r.randint(10, 20)
    copy = r.choice(['b = a', 'b = a[:]', 'b = list(a)', 'b = a.copy()'])
    return 3, f'a = {a}\n{copy}\nb.append({v})\nprint(len(a))', 'lists'


def fam_convert(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    e = r.choice([f'str({a}) + str({b})', f'int("{a}{b}") + {b}', f'"{a}" * {b % 3 + 1}',
                  f'float({a}) / 2', f'int({a}.9)', f'bool({a % 2})'])
    return 1, f'print({e})', 'types'


def fam_range_len(r):
    a, b, c = r.randint(0, 5), r.randint(10, 30), r.randint(2, 5)
    return 2, f'print(len(range({a}, {b}, {c})))', 'loops'


def fam_nested(r):
    m = [[r.randint(1, 9) for _ in range(3)] for _ in range(3)]
    i, j = r.randint(0, 2), r.randint(0, 2)
    e = r.choice([f'm[{i}][{j}]', f'm[{i}][-1]', f'm[-1][{j}]', f'sum(m[{i}])', 'm[1][1] * len(m)'])
    return 2, f'm = {m}\nprint({e})', 'lists'


def fam_except(r):
    risky = r.choice(['1 / 0', 'int("abc")', '[1, 2][5]', '{"a": 1}["b"]', '"x" + 1'])
    catch = r.choice(['ZeroDivisionError', 'ValueError', 'IndexError', 'KeyError', 'TypeError'])
    return 3, (f'try:\n    print({risky})\nexcept {catch}:\n    print("caught")\n'
               f'except Exception:\n    print("other")'), 'errors'


def fam_lambda(r):
    k = r.randint(1, 5)
    xs = r.sample(range(1, 10), 3)
    f = r.choice([f'list(map(lambda x: x + {k}, {xs}))', f'list(filter(lambda x: x > {k}, {xs}))',
                  f'sorted({xs}, key=lambda x: -x)'])
    return 2, f'print({f})', 'functions'


def fam_reverse(r):
    w = r.choice(WORDS + ['level', 'radar', 'noon', 'civic'])
    return 1, f'w = "{w}"\nprint(w == w[::-1])', 'strings'


def fam_scope(r):
    a, b = r.randint(1, 9), r.randint(10, 20)
    g = r.choice([True, False])
    inner = f'    global x\n    x = {b}' if g else f'    x = {b}'
    return 3, f'x = {a}\n\ndef change():\n{inner}\n\nchange()\nprint(x)', 'functions'


def fam_anyall(r):
    xs = [r.randint(0, 9) for _ in range(4)]
    f = r.choice(['any', 'all'])
    k = r.randint(2, 8)
    return 2, f'print({f}(x > {k} for x in {xs}))', 'conditions'


def fam_round(r):
    x = r.choice([0.5, 1.5, 2.5, 3.5, 2.675, 1.25, 7.45]) + r.choice([0, 10])
    nd = r.choice([None, 1])
    call = f'round({x})' if nd is None else f'round({x}, 1)'
    return 3, f'print({call})', 'types'


def fam_fstring(r):
    x = r.choice([3.14159, 2.71828, 9.8, 1.4142]) * r.randint(1, 4)
    w = r.randint(1, 3)
    return 2, f'x = {x}\nprint(f"{{x:.{w}f}}")', 'strings'


def fam_counter(r):
    w = r.choice(WORDS)
    return 2, f'counts = {{}}\nfor ch in "{w}":\n    counts[ch] = counts.get(ch, 0) + 1\nprint(max(counts.values()))', 'dicts'


def fam_class(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    return 3, (f'class Box:\n    def __init__(self, v):\n        self.v = v\n\n    def grow(self, n):\n'
               f'        self.v += n\n        return self\n\nprint(Box({a}).grow({b}).grow(1).v)'), 'classes'


def fam_closure(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    return 3, f'''def make(n):
    def add(x):
        return x + n
    return add

plus = make({a})
print(plus({b}) * 2)''', 'functions'


def fam_mutable_default(r):
    n = r.randint(2, 4)
    return 3, f'''def add(x, items=[]):
    items.append(x)
    return items

for i in range({n}):
    out = add(i)
print(len(out))''', 'functions'


def fam_dict_comp(r):
    ws = r.sample(WORDS, 3)
    return 3, f'''d = {{w: len(w) for w in {ws}}}
print(sum(d.values()) - max(d.values()))''', 'dicts'


def fam_tuple_sort(r):
    ps = [(r.choice(NAMES), r.randint(1, 9)) for _ in range(3)]
    k = r.choice(['lambda p: p[1]', 'lambda p: p[0]', 'lambda p: -p[1]'])
    return 3, f'''people = {ps}
print(sorted(people, key={k})[0][0])''', 'lists'


def fam_gen_sum(r):
    n, k = r.randint(5, 12), r.randint(2, 4)
    return 3, f'print(sum(i for i in range({n}) if i % {k}))', 'loops'


def fam_loop_mutation(r):
    xs = r.sample(range(1, 10), 4)
    return 3, f'''xs = {xs}
for i in range(len(xs)):
    xs[i] = xs[i] * i
print(xs[-1] + xs[1])''', 'lists'


def fam_string_build(r):
    w = r.choice(WORDS)
    return 3, f'''out = ""
for i, ch in enumerate("{w}"):
    if i % 2 == 0:
        out += ch.upper()
print(out)''', 'strings'


def fam_while_else(r):
    n = r.randint(2, 6)
    t = r.randint(1, 8)
    return 3, f'''i = 0
while i < {n}:
    if i == {t}:
        break
    i += 1
else:
    i = -1
print(i)''', 'loops'


FAMILIES = [
    fam_arith, fam_divmod, fam_power, fam_repeat, fam_slice, fam_negindex, fam_step, fam_methods,
    fam_split_join, fam_append, fam_comp, fam_sum_range, fam_while, fam_branch, fam_dict_get,
    fam_dict_loop, fam_set, fam_set_ops, fam_default_arg, fam_recursion, fam_swap, fam_sort,
    fam_minmax, fam_bool, fam_chain, fam_enumerate, fam_zip, fam_alias, fam_convert, fam_range_len,
    fam_nested, fam_except, fam_lambda, fam_reverse, fam_scope, fam_anyall, fam_round, fam_fstring,
    fam_counter, fam_class, fam_closure, fam_mutable_default, fam_dict_comp, fam_tuple_sort,
    fam_gen_sum, fam_loop_mutation, fam_string_build, fam_while_else,
]

NL = chr(10)

# Fill the blank: one keyword is missing; the program shows what it does.
BLANKS = [
    ('___ i in range({n}):\n    print(i)', 'for', ['while', 'if', 'def'], 'A for loop walks through a range.', 1),
    ('___ greet(name):\n    return "Hi " + name', 'def', ['class', 'func', 'lambda'], 'def defines a function.', 1),
    ('def area(w, h):\n    ___ w * h', 'return', ['print', 'yield', 'break'], 'return sends a value back.', 1),
    ('x = {n}\n___ x > 3:\n    print("big")', 'if', ['for', 'while', 'elif'], 'if runs a block only when the test is true.', 1),
    ('n = {n}\n___ n > 0:\n    n -= 1', 'while', ['for', 'if', 'loop'], 'while repeats as long as the test stays true.', 1),
    ('___ math\nprint(math.sqrt({sq}))', 'import', ['include', 'using', 'require'], 'import loads a module.', 1),
    ('for i in range({n}):\n    if i == 2:\n        ___\n    print(i)', 'continue', ['pass', 'return', 'yield'], 'continue skips to the next turn of the loop.', 2),
    ('for i in range(10):\n    if i == {n}:\n        ___\n    print(i)', 'break', ['continue', 'stop', 'exit'], 'break leaves the loop early.', 2),
    ('___ Dog:\n    def bark(self):\n        return "woof"', 'class', ['def', 'struct', 'object'], 'class defines a new type.', 2),
    ('try:\n    x = 1 / 0\n___ ZeroDivisionError:\n    x = 0', 'except', ['catch', 'finally', 'error'], 'except handles an error from the try block.', 2),
    ('def squares(n):\n    for i in range(n):\n        ___ i * i', 'yield', ['return', 'give', 'emit'], 'yield makes a generator that hands out values one by one.', 3),
    ('with open("notes.txt") ___ f:\n    text = f.read()', 'as', ['in', 'to', 'is'], 'with ... as names the opened file.', 2),
    ('nums = [1, 2, 3]\nprint({n} ___ nums)', 'in', ['of', 'on', 'at'], 'in tests whether a value is in a collection.', 1),
    ('x = None\nprint(x ___ None)', 'is', ['==', 'equals', 'as'], 'is checks identity; it is how you test for None.', 2),
    ('def f():\n    ___ count\n    count = {n}', 'global', ['static', 'var', 'outer'], 'global lets a function assign a module-level name.', 3),
    ('square = ___ x: x * x\nprint(square({n}))', 'lambda', ['def', 'fn', 'func'], 'lambda makes a small anonymous function.', 2),
]


def blanks(r):
    out = []
    for tpl, right, wrongs, why, lvl in BLANKS:
        for n in range(2, 9):
            code = tpl.format(n=n, sq=n * n)
            out.append(item(SUBJECT, lvl, 'Fill the blank', 'Which keyword completes the code?',
                            right, wrongs, why, 'code:keywords', code=code))
    return out


MUTATIONS = [
    (r'\+=', '-='), (r'-=', '+='), (r'\*=', '+='), (r' // ', ' / '), (r' % ', ' // '),
    (r' \+ ', ' - '), (r' - ', ' + '), (r' \* ', ' + '), (r' < ', ' <= '), (r' > ', ' >= '),
    (r'\band\b', 'or'), (r'\bor\b', 'and'), (r'\[::-1\]', ''), (r'\[::(-?\d)\]', '[::1]'),
    (r'\.upper\(\)', '.lower()'), (r'\.find\(', '.count('), (r'reverse=True', 'reverse=False'),
    (r'key=len', 'key=str'), (r'\bmax\(', 'min('), (r'\bany\(', 'all('), (r'\ball\(', 'any('),
    (r'start=1', 'start=0'), (r'start=0', 'start=1'), (r'b = a\[:\]', 'b = a'),
    (r'\.append\(', '.insert(0, '), (r'return 1\b', 'return 0'), (r'\bglobal x', 'pass'),
]


def mutants(code, r):
    """Realistic slips: one operator, number or call changed."""
    import re
    outs = []
    for pat, rep in MUTATIONS:
        if re.search(pat, code):
            outs.append(re.sub(pat, rep, code, count=1))
    # Off by one on a number in the code.
    nums = list(re.finditer(r'(?<![\w.])(\d+)(?![\w.])', code))
    r.shuffle(nums)
    for m in nums[:4]:
        n = int(m.group(1))
        for d in (1, -1):
            if n + d >= 0:
                outs.append(code[:m.start()] + str(n + d) + code[m.end():])
    r.shuffle(outs)
    return outs


def ok(o, out=None):
    return bool(o) and NL not in o and len(o) <= 40 and o != out


def generate(target=1700, seed=11):
    r = rng(seed)
    items = []
    keys = set()
    tries = 0
    while len(items) < target and tries < target * 60:
        fam = FAMILIES[tries % len(FAMILIES)]
        tries += 1
        level, code, topic = fam(r)
        if code in keys:
            continue
        out = run(code)
        if not ok(out):
            continue
        wrong = []
        for m in mutants(code, r):
            o = run(m)
            if ok(o, out) and o not in wrong:
                wrong.append(o)
        # Not enough realistic slips: the same family's other outputs.
        for _ in range(10):
            if len(wrong) >= 3:
                break
            _, other, _ = fam(r)
            o = run(other)
            if ok(o, out) and o not in wrong:
                wrong.append(o)
        if out != 'Error' and len(wrong) < 3:
            wrong.append('Error')
        it = item(SUBJECT, level, 'What does this print?', 'What is the output?', out, wrong,
                  f'Running it prints {out}.', f'code:{topic}', code=code)
        if it:
            keys.add(code)
            items.append(it)
    items = dedupe(items)
    items += dedupe(blanks(r))
    return dedupe(items)


if __name__ == '__main__':
    from common import write
    print('python', write('python', generate()))
