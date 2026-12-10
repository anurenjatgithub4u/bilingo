"""JavaScript "What does this log?" reels, verified by running every snippet
in Node (tool/gen/run_js.js). Wrong answers are the real output of the same
program with one realistic slip (an operator, number or method changed)."""
import json
import pathlib
import re
import subprocess

from common import dedupe, item, rng

SUBJECT = 'javascript'
HERE = pathlib.Path(__file__).resolve().parent

WORDS = ['react', 'node', 'reels', 'coding', 'ghost', 'learn', 'array', 'object',
         'banana', 'galaxy', 'rocket', 'planet', 'binary', 'syntax', 'module', 'promise']
NAMES = ['ana', 'ben', 'cara', 'dev', 'eli', 'farah', 'gus', 'hana', 'ivan', 'jo']


def run_all(codes):
    res = subprocess.run(['node', str(HERE / 'run_js.js')], input=json.dumps(codes),
                         capture_output=True, text=True, encoding='utf-8', timeout=600)
    return json.loads(res.stdout)


def f_arith(r):
    a, b, c = r.randint(2, 12), r.randint(1, 9), r.randint(2, 5)
    return 1, f'let x = {a};\nx += {b};\nx *= {c};\nconsole.log(x);', 'variables'


def f_mod(r):
    a, b = r.randint(10, 60), r.randint(2, 9)
    return 1, f'console.log({a} % {b}, Math.floor({a} / {b}));', 'operators'


def f_coerce(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    e = r.choice([f'"{a}" + {b}', f'"{a}" - {b}', f'"{a}" * "{b}"', f'{a} + {b} + "{a}"',
                  f'"{a}" + {b} + {a}', f'true + {a}', f'[] + {a}', f'"{a}" == {a}', f'"{a}" === {a}'])
    return 2, f'console.log({e});', 'types'


def f_typeof(r):
    v = r.choice(['42', '"hi"', 'null', 'undefined', '[]', '{}', 'NaN', '() => 1', 'true', '3.5'])
    return 2, f'console.log(typeof {v});', 'types'


def f_truthy(r):
    v = r.choice(['0', '""', '"0"', '[]', 'null', '" "', 'NaN', '1', '{}', '-1'])
    return 2, f'console.log({v} ? "yes" : "no");', 'conditions'


def f_strmeth(r):
    w = r.choice(WORDS)
    m = r.choice([f'"{w}".toUpperCase()', f'"{w}".slice(1, 4)', f'"{w}".includes("{w[2]}")',
                  f'"{w}".indexOf("{w[1]}")', f'"{w}".repeat(2)', f'"{w}".length',
                  f'"{w}".at(-1)', f'"{w}".split("").reverse().join("")', f'"{w}".charAt(2)',
                  f'"{w}".padStart({len(w) + 2}, "*")'])
    return 1, f'console.log({m});', 'strings'


def f_template(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    n = r.choice(NAMES)
    return 1, f'const name = "{n}";\nconsole.log(`${{name}} has ${{{a} + {b}}} points`);', 'strings'


def f_push(r):
    a = r.sample(range(1, 9), 3)
    b = r.randint(10, 20)
    op = r.choice([f'nums.push({b});', 'nums.pop();', f'nums.unshift({b});', 'nums.shift();',
                   f'nums.splice(1, 1);'])
    return 1, f'const nums = {a};\n{op}\nconsole.log(nums.length, nums[0]);', 'arrays'


def f_map(r):
    xs = r.sample(range(1, 10), 4)
    k = r.randint(1, 4)
    e = r.choice([f'xs.map(x => x * {k})', f'xs.filter(x => x > {k + 2})', f'xs.map((x, i) => x + i)',
                  f'xs.reduce((a, b) => a + b, {k})', f'xs.find(x => x > {k + 3})', f'xs.some(x => x > 8)',
                  f'xs.every(x => x > {k})', f'xs.indexOf({xs[2]})', f'xs.slice(1, 3)', f'xs.includes({k})'])
    return 2, f'const xs = {xs};\nconsole.log({e});', 'arrays'


def f_sort(r):
    xs = r.sample([1, 2, 5, 9, 10, 21, 3, 100, 25], 4)
    e = r.choice(['[...xs].sort()', '[...xs].sort((a, b) => a - b)', '[...xs].sort((a, b) => b - a)'])
    return 3, f'const xs = {xs};\nconsole.log({e}[0]);', 'arrays'


def f_spread(r):
    a, b = r.sample(range(1, 9), 2), r.sample(range(1, 9), 2)
    e = r.choice(['[...a, ...b].length', 'Math.max(...a, ...b)', '[...a, ...b][2]', 'a.concat(b).indexOf(b[0])'])
    return 2, f'const a = {a};\nconst b = {b};\nconsole.log({e});', 'arrays'


def f_loop(r):
    a, b, s = r.randint(0, 3), r.randint(6, 15), r.randint(1, 3)
    return 1, f'let total = 0;\nfor (let i = {a}; i < {b}; i += {s}) {{\n  total += i;\n}}\nconsole.log(total);', 'loops'


def f_while(r):
    n, d = r.randint(20, 100), r.randint(2, 3)
    return 2, f'let n = {n};\nlet steps = 0;\nwhile (n > 1) {{\n  n = Math.floor(n / {d});\n  steps++;\n}}\nconsole.log(steps);', 'loops'


def f_ternary(r):
    x = r.randint(-5, 25)
    a, b = r.randint(0, 10), r.randint(11, 20)
    return 1, f'const x = {x};\nconsole.log(x < {a} ? "low" : x < {b} ? "mid" : "high");', 'conditions'


def f_object(r):
    keys = r.sample(NAMES, 3)
    vals = [r.randint(1, 9) for _ in keys]
    o = ', '.join(f'{k}: {v}' for k, v in zip(keys, vals))
    e = r.choice(['Object.keys(o).length', f'o.{keys[1]}', f'o.{r.choice(NAMES)} ?? 0',
                  'Object.values(o).reduce((a, b) => a + b)', f'"{keys[0]}" in o'])
    return 1, f'const o = {{ {o} }};\nconsole.log({e});', 'objects'


def f_destructure(r):
    xs = r.sample(range(1, 9), 4)
    e = r.choice(['const [a, , b] = xs;\nconsole.log(a + b);', 'const [first, ...rest] = xs;\nconsole.log(rest.length, first);',
                  'let [a, b] = xs;\n[a, b] = [b, a];\nconsole.log(a, b);'])
    return 2, f'const xs = {xs};\n{e}', 'syntax'


def f_default(r):
    k, x = r.randint(2, 5), r.randint(1, 9)
    call = r.choice([f'f({x})', f'f({x}, {k + 1})', f'f({x}, undefined)', f'f({x}, null)'])
    return 2, f'function f(a, b = {k}) {{\n  return a * b;\n}}\nconsole.log({call});', 'functions'


def f_arrow(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    e = r.choice([f'const add = (x, y) => x + y;\nconsole.log(add({a}, {b}));',
                  f'const sq = x => x * x;\nconsole.log(sq({a}) - {b});',
                  f'const f = () => ({{ v: {a} }});\nconsole.log(f().v + {b});'])
    return 1, e, 'functions'


def f_closure(r):
    a, b = r.randint(1, 9), r.randint(1, 5)
    return 3, (f'function counter() {{\n  let n = {a};\n  return () => (n += {b});\n}}\n'
               f'const next = counter();\nnext();\nconsole.log(next());'), 'functions'


def f_scope(r):
    a, b = r.randint(1, 9), r.randint(10, 20)
    kind = r.choice(['let', 'var'])
    return 3, f'{kind} x = {a};\nif (true) {{\n  {kind} x = {b};\n}}\nconsole.log(x);', 'syntax'


def f_math(r):
    x = r.choice([2.5, 3.5, -2.5, 7.49, 4.6, -1.2]) + r.choice([0, 10])
    e = r.choice([f'Math.round({x})', f'Math.floor({x})', f'Math.ceil({x})', f'Math.trunc({x})', f'Math.abs({x})'])
    return 2, f'console.log({e});', 'numbers'


def f_parse(r):
    a = r.randint(1, 99)
    e = r.choice([f'parseInt("{a}px")', f'Number("{a}px")', f'parseInt("{a}.9")', f'Number("")',
                  f'parseFloat("{a}.5kg")', f'Number("{a}") + 1', f'String({a}) + 1'])
    return 2, f'console.log({e});', 'numbers'


def f_set(r):
    xs = [r.randint(1, 6) for _ in range(r.randint(5, 8))]
    return 1, f'console.log(new Set({xs}).size);', 'collections'


def f_json(r):
    k, v = r.choice(NAMES), r.randint(1, 9)
    e = r.choice([f'JSON.stringify({{ {k}: {v} }})', f'JSON.parse(\'{{"{k}": {v}}}\').{k} + 1',
                  f'JSON.stringify([{v}, "{k}"])'])
    return 2, f'console.log({e});', 'objects'


def f_switch(r):
    x = r.randint(1, 4)
    return 3, (f'let out = "";\nswitch ({x}) {{\n  case 1:\n    out += "a";\n  case 2:\n    out += "b";\n'
               f'    break;\n  case 3:\n    out += "c";\n  default:\n    out += "d";\n}}\nconsole.log(out);'), 'conditions'


def f_strict(r):
    a = r.choice(['0', '""', 'null', 'undefined', '"0"', 'false', 'NaN'])
    b = r.choice(['0', '""', 'null', 'undefined', '"0"', 'false', 'NaN'])
    op = r.choice(['==', '==='])
    return 3, f'console.log({a} {op} {b});', 'types'


def f_count(r):
    w = r.choice(WORDS)
    return 2, f'const counts = {{}};\nfor (const ch of "{w}") {{\n  counts[ch] = (counts[ch] || 0) + 1;\n}}\nconsole.log(Math.max(...Object.values(counts)));', 'objects'


def f_class(r):
    a, b = r.randint(1, 9), r.randint(1, 9)
    return 3, (f'class Box {{\n  constructor(v) {{\n    this.v = v;\n  }}\n  grow(n) {{\n    this.v += n;\n    return this;\n  }}\n}}\n'
               f'console.log(new Box({a}).grow({b}).grow(1).v);'), 'classes'


def f_nested(r):
    m = [[r.randint(1, 9) for _ in range(3)] for _ in range(3)]
    i, j = r.randint(0, 2), r.randint(0, 2)
    e = r.choice([f'm[{i}][{j}]', f'm[{i}].length + m[{j}][0]', f'm.flat().length', f'm[{i}].reduce((a, b) => a + b)'])
    return 2, f'const m = {m};\nconsole.log({e});', 'arrays'


def f_optional(r):
    n = r.choice(NAMES)
    e = r.choice(['user?.address?.city', 'user.address?.city ?? "none"', 'user.name?.length',
                  'user?.age || 18', 'user?.age ?? 18'])
    return 3, f'const user = {{ name: "{n}", age: 0 }};\nconsole.log({e});', 'objects'


FAMILIES = [f_arith, f_mod, f_coerce, f_typeof, f_truthy, f_strmeth, f_template, f_push, f_map, f_sort,
            f_spread, f_loop, f_while, f_ternary, f_object, f_destructure, f_default, f_arrow, f_closure,
            f_scope, f_math, f_parse, f_set, f_json, f_switch, f_strict, f_count, f_class, f_nested, f_optional]

MUTATIONS = [
    (r'\+=', '-='), (r'\*=', '+='), (r' % ', ' / '), (r' \+ ', ' - '), (r' - ', ' + '), (r' \* ', ' + '),
    (r' < ', ' <= '), (r' > ', ' >= '), (r'===', '=='), (r'==(?!=)', '==='), (r'\blet\b', 'var'),
    (r'\bvar\b', 'let'), (r'\.push\(', '.unshift('), (r'\.pop\(\)', '.shift()'), (r'Math\.floor', 'Math.round'),
    (r'Math\.round', 'Math.floor'), (r'Math\.ceil', 'Math.floor'), (r'parseInt', 'Number'), (r'\?\?', '||'),
    (r'\|\|', '??'), (r'\.some\(', '.every('), (r'\.every\(', '.some('), (r'break;\n', ''), (r'b - a', 'a - b'),
    (r'a - b', 'b - a'), (r'\.slice\(1', '.slice(0'), (r'\.toUpperCase', '.toLowerCase'),
]


def mutants(code, r):
    outs = []
    for pat, rep in MUTATIONS:
        if re.search(pat, code):
            outs.append(re.sub(pat, rep, code, count=1))
    nums = list(re.finditer(r'(?<![\w.$])(\d+)(?![\w.])', code))
    r.shuffle(nums)
    for m in nums[:4]:
        n = int(m.group(1))
        for d in (1, -1):
            if n + d >= 0:
                outs.append(code[:m.start()] + str(n + d) + code[m.end():])
    r.shuffle(outs)
    return outs[:10]


def ok(o, out=None):
    return isinstance(o, str) and o and '\n' not in o and len(o) <= 40 and o != out


def generate(target=1100, seed=21):
    r = rng(seed)
    cands = []
    keys = set()
    tries = 0
    while len(cands) < target * 1.4 and tries < target * 40:
        fam = FAMILIES[tries % len(FAMILIES)]
        tries += 1
        level, code, topic = fam(r)
        if code in keys:
            continue
        keys.add(code)
        others = [fam(r)[1] for _ in range(6)]
        cands.append((level, code, topic, mutants(code, r), others))
    # One Node run for everything.
    flat = []
    for _, code, _, muts, others in cands:
        flat += [code] + muts + others
    results = iter(run_all(flat))
    items = []
    for level, code, topic, muts, others in cands:
        out = next(results)
        mo = [next(results) for _ in muts]
        oo = [next(results) for _ in others]
        if not ok(out):
            continue
        wrong = []
        for o in mo + oo:
            if ok(o, out) and o not in wrong:
                wrong.append(o)
        if out != 'Error' and len(wrong) < 3:
            wrong.append('Error')
        it = item(SUBJECT, level, 'What does this log?', 'What is the output?', out, wrong,
                  f'Running it logs {out}.', f'code:{topic}', code=code)
        if it:
            items.append(it)
        if len(items) >= target:
            break
    return dedupe(items)


if __name__ == '__main__':
    from common import write
    print('javascript', write('javascript', generate()))
