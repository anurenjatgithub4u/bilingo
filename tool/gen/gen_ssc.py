"""SSC (CGL, CHSL, MTS) practice: Quantitative Aptitude and Reasoning worked
out by code, English from checked word lists, General Awareness from tables
of fixed facts. Answers are computed or come from the tables; a question is
skipped if it can't get four different options."""
import math

from common import dedupe, item, near, num, rng
import gen_facts as F

S = 'ssc'
LABEL = {'quant': 'Quantitative Aptitude', 'reasoning': 'Reasoning', 'english': 'English', 'gk': 'General Awareness'}


def q(level, section, sub, prompt, right, wrongs, why):
    return item(S, level, LABEL[section], prompt, right, wrongs, why, f'{section}:{sub}')


def rupees(x):
    return f'₹{num(x)}'


# ------------------------------------------------------------------ quant
def quant(r):
    out = []
    for _ in range(70):
        p = r.choice([5, 10, 12, 15, 20, 25, 30, 40, 45, 60, 75, 80])
        n = r.choice(range(40, 2001, 20))
        a = p * n / 100
        out.append(q(1, 'quant', 'percentage', f'What is {p}% of {n}?', num(a), near(a, r), f'{p}% of {n} = {p} × {n} ÷ 100 = {num(a)}.'))
    for _ in range(60):
        a = r.choice(range(200, 2001, 50))
        p = r.choice([5, 10, 15, 20, 25, 30, 40, 50])
        b = a * (100 + p) // 100
        if a * (100 + p) % 100:
            continue
        out.append(q(2, 'quant', 'percentage', f'A price rises from ₹{a} to ₹{b}. By what percent did it rise?', f'{p}%',
                     [f'{x}%' for x in (p + 5, p - 5 if p > 5 else p + 10, round((b - a) * 100 / b, 1), p * 2)],
                     f'Rise = {b - a}; {b - a} ÷ {a} × 100 = {p}%.'))
    for _ in range(70):
        cp = r.choice(range(100, 2001, 20))
        p = r.choice([5, 10, 12, 15, 20, 25, 30, 40])
        loss = r.random() < 0.35
        sp = cp * (100 - p if loss else 100 + p) / 100
        if sp != int(sp):
            continue
        word = 'loss' if loss else 'profit'
        out.append(q(2, 'quant', 'profit and loss', f'An article bought for ₹{cp} is sold for ₹{int(sp)}. What is the {word} percent?',
                     f'{p}%', [f'{x}%' for x in (p + 5, p * 2, abs(p - 5) or 2, p + 10)],
                     f'{word.capitalize()} = {abs(int(sp) - cp)}; {abs(int(sp) - cp)} ÷ {cp} × 100 = {p}%.'))
    for _ in range(50):
        m = r.choice(range(200, 5001, 100))
        d = r.choice([5, 10, 15, 20, 25, 30, 40])
        sp = m * (100 - d) / 100
        out.append(q(1, 'quant', 'discount', f'An item marked ₹{m} is sold at a {d}% discount. What is the selling price?',
                     rupees(sp), [rupees(x) for x in (m * d / 100, m - d, sp - m * 5 / 100, sp + m * 5 / 100)],
                     f'Discount = {d}% of {m} = {num(m * d / 100)}; price = {num(sp)}.'))
    for d1 in (10, 15, 20, 25, 30, 40):
        for d2 in (5, 10, 20, 25):
            single = d1 + d2 - d1 * d2 / 100
            out.append(q(3, 'quant', 'discount', f'Two successive discounts of {d1}% and {d2}% equal a single discount of?',
                         f'{num(single)}%', [f'{num(x)}%' for x in (d1 + d2, single + 2, single - 1.5, d1 * d2 / 10)],
                         f'{d1} + {d2} − ({d1} × {d2})/100 = {num(single)}%.'))
    for _ in range(60):
        p = r.choice(range(1000, 20001, 500))
        rate = r.choice([4, 5, 6, 8, 10, 12, 15])
        t = r.choice([2, 3, 4, 5])
        si = p * rate * t / 100
        out.append(q(1, 'quant', 'interest', f'What is the simple interest on ₹{p} at {rate}% a year for {t} years?',
                     rupees(si), [rupees(x) for x in (si / t, si * 1.5, si + p * rate / 100, p * rate / 100 * (t - 1) or si * 2)],
                     f'SI = P × R × T ÷ 100 = {p} × {rate} × {t} ÷ 100 = {num(si)}.'))
    for p in range(1000, 20001, 1000):
        for rate in (5, 10, 20):
            ci = p * ((1 + rate / 100) ** 2 - 1)
            if abs(ci - round(ci)) > 1e-6:
                continue
            ci = round(ci)
            si = p * rate * 2 // 100
            out.append(q(3, 'quant', 'interest', f'What is the compound interest on ₹{p} at {rate}% a year for 2 years?',
                         rupees(ci), [rupees(x) for x in (si, ci + p * rate // 100, ci - p * rate * rate // 20000 * 2, ci * 2)],
                         f'CI = {p} × (1 + {rate}/100)² − {p} = {ci}.'))
    for _ in range(50):
        xs = [r.randint(10, 99) for _ in range(5)]
        s = sum(xs)
        if s % 5:
            xs[0] += 5 - s % 5
            s = sum(xs)
        a = s // 5
        out.append(q(1, 'quant', 'average', f'What is the average of {", ".join(map(str, xs))}?', a, [a + 1, a - 2, a + 3, a - 1],
                     f'Sum {s} ÷ 5 = {a}.'))
    for _ in range(60):
        a, b = r.choice([(1, 2), (2, 3), (3, 4), (3, 5), (2, 5), (4, 5), (5, 7), (3, 7)])
        n = (a + b) * r.randint(10, 120)
        share = n * a // (a + b)
        out.append(q(2, 'quant', 'ratio', f'₹{n} is divided between A and B in the ratio {a}:{b}. What is A’s share?',
                     rupees(share), [rupees(x) for x in (n * b // (a + b), share + n // (a + b), n // 2, share - n // (a + b))],
                     f'A gets {a}/{a + b} of {n} = {share}.'))
    for a in range(4, 41):
        for b in range(a + 1, 61):
            if (a * b) % (a + b) or r.random() > 0.35:
                continue
            t = a * b // (a + b)
            out.append(q(2, 'quant', 'time and work', f'A can do a job in {a} days and B in {b} days. Together, in how many days?',
                         f'{t} days', [f'{x} days' for x in ((a + b) // 2, t + 2, t - 1 or t + 3, b - a)],
                         f'Together they do 1/{a} + 1/{b} = 1/{t} of the job a day.'))
    for v in range(18, 217, 18):
        ms = v * 5 // 18
        out.append(q(1, 'quant', 'speed', f'{v} km/h is how many metres per second?', f'{ms} m/s',
                     [f'{x} m/s' for x in (v * 18 // 5, ms + 5, ms * 2, ms - 2)], f'Multiply by 5/18: {v} × 5/18 = {ms}.'))
        for length in (100, 120, 150, 180, 200, 240, 250, 300):
            if length % ms or r.random() > 0.4:
                continue
            t = length // ms
            out.append(q(2, 'quant', 'speed', f'A {length} m long train runs at {v} km/h. How long does it take to pass a pole?',
                         f'{t} seconds', [f'{x} seconds' for x in (t * 2, t + 3, length // v or t + 5, t - 2 or t + 1)],
                         f'{v} km/h = {ms} m/s; {length} ÷ {ms} = {t} s.'))
    for _ in range(60):
        g = r.choice([2, 3, 4, 5, 6, 8, 9, 12, 15])
        a, b = g * r.randint(2, 12), g * r.randint(2, 12)
        if a == b:
            continue
        h = math.gcd(a, b)
        lcm = a * b // h
        out.append(q(1, 'quant', 'hcf and lcm', f'What is the HCF of {a} and {b}?', h, [h * 2, h + 1, min(a, b), max(1, h // 2) if h > 2 else h + 3],
                     f'The highest number dividing both is {h}.'))
        out.append(q(2, 'quant', 'hcf and lcm', f'What is the LCM of {a} and {b}?', lcm, [a * b if a * b != lcm else lcm * 2, lcm // 2 if lcm % 2 == 0 else lcm + a, lcm + b, h],
                     f'LCM = {a} × {b} ÷ HCF {h} = {lcm}.'))
    for n in range(11, 100):
        if r.random() < 0.5:
            out.append(q(1, 'quant', 'roots', f'What is √{n * n}?', n, [n + 1, n - 1, n + 2, n * 2], f'{n} × {n} = {n * n}.'))
    for _ in range(80):
        a, b, c, d = r.randint(10, 99), r.randint(2, 15), r.randint(2, 15), r.randint(1, 50)
        v = a + b * c - d
        out.append(q(1, 'quant', 'simplification', f'Simplify: {a} + {b} × {c} − {d}', v, [(a + b) * c - d, a + b * (c - d), v + 10, v - b],
                     f'Multiply first: {b} × {c} = {b * c}; {a} + {b * c} − {d} = {v}.'))
    return out


# -------------------------------------------------------------- reasoning
LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
WORDS = ['CAT', 'DOG', 'SUN', 'PEN', 'BOOK', 'TREE', 'FISH', 'MILK', 'BIRD', 'RAIN', 'GOLD', 'LAMP', 'ROAD', 'SHIP', 'WIND',
         'KING', 'SALT', 'DESK', 'BELL', 'COLD', 'FARM', 'HAND', 'JUMP', 'LION', 'MOON', 'NOSE', 'PARK', 'ROSE', 'STAR', 'TIME']
DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']


def shift(word, k):
    return ''.join(LETTERS[(LETTERS.index(c) + k) % 26] for c in word)


def is_prime(n):
    return n > 1 and all(n % d for d in range(2, int(n ** 0.5) + 1))


def reasoning(r):
    out = []
    for _ in range(70):
        a, d = r.randint(2, 40), r.randint(2, 15)
        seq = [a + d * i for i in range(6)]
        out.append(q(1, 'reasoning', 'series', f'Find the next number: {", ".join(map(str, seq[:5]))}, ?', seq[5],
                     [seq[5] + d, seq[5] - 1, seq[5] + 2, seq[4] + d * 2 + 1], f'Each number goes up by {d}.'))
    for _ in range(40):
        a, m = r.randint(1, 6), r.choice([2, 3, 4])
        seq = [a * m ** i for i in range(6)]
        out.append(q(2, 'reasoning', 'series', f'Find the next number: {", ".join(map(str, seq[:5]))}, ?', seq[5],
                     [seq[5] + seq[4], seq[4] * m + m, seq[5] - a, seq[4] + seq[3]], f'Each number is {m} times the one before.'))
    for _ in range(50):
        a, d, e = r.randint(1, 20), r.randint(1, 5), r.randint(1, 4)
        seq = [a]
        for i in range(5):
            seq.append(seq[-1] + d + e * i)
        out.append(q(3, 'reasoning', 'series', f'Find the next number: {", ".join(map(str, seq[:5]))}, ?', seq[5],
                     [seq[5] + e, seq[5] - e, seq[4] + d, seq[5] + 1], f'The gaps grow by {e}: {", ".join(str(seq[i + 1] - seq[i]) for i in range(5))}.'))
    for s in range(1, 15):
        seq = [(s + i) ** 2 for i in range(5)]
        out.append(q(2, 'reasoning', 'series', f'Find the next number: {", ".join(map(str, seq[:4]))}, ?', seq[4],
                     [seq[4] + 1, seq[3] + 2 * (s + 3), seq[4] - 2, seq[4] + s], f'They are the squares of {s} to {s + 4}.'))
    for _ in range(50):
        start, k = r.randint(1, 7), r.randint(2, 4)
        seq = [LETTERS[start + k * i] for i in range(5)]
        out.append(q(2, 'reasoning', 'letter series', f'Find the next letter: {", ".join(seq[:4])}, ?', seq[4],
                     [LETTERS[start + k * 4 + 1], LETTERS[start + k * 4 - 1], LETTERS[start + k * 3 + 1], LETTERS[start + k * 4 + 2]],
                     f'Each letter jumps {k} places forward.'))
    for _ in range(80):
        k = r.choice([1, 2, 3, -1, -2])
        a, b = r.sample(WORDS, 2)
        right = shift(b, k)
        out.append(q(2, 'reasoning', 'coding', f'If {a} is written as {shift(a, k)}, how is {b} written?', right,
                     [shift(b, k + 1), shift(b, -k), shift(b, k)[::-1], shift(b, k - 1) if k != 1 else shift(b, 2)],
                     f'Each letter moves {abs(k)} place{"s" if abs(k) > 1 else ""} {"forward" if k > 0 else "back"}.'))
    for n in range(1, 27):
        out.append(q(1, 'reasoning', 'alphabet', f'Which letter is {n}{"st" if n % 10 == 1 and n != 11 else "nd" if n % 10 == 2 and n != 12 else "rd" if n % 10 == 3 and n != 13 else "th"} from the right in the English alphabet?',
                     LETTERS[26 - n], [LETTERS[n - 1] if LETTERS[n - 1] != LETTERS[26 - n] else 'A', LETTERS[(27 - n) % 26], LETTERS[(25 - n) % 26], LETTERS[(24 - n) % 26]],
                     f'{n}th from the right is {27 - n}th from the left: {LETTERS[26 - n]}.'))
    squares = [i * i for i in range(4, 20)]
    for _ in range(40):
        three = r.sample(squares, 3)
        odd = r.choice(three) + r.choice([1, 2, -1, 3])
        if odd in squares:
            continue
        out.append(q(2, 'reasoning', 'odd one out', f'Which is the odd one out: {", ".join(map(str, sorted(three + [odd])))}?', odd, three,
                     f'All the others are perfect squares; {odd} is not.'))
    primes = [p for p in range(11, 100) if is_prime(p)]
    odds = [n for n in range(15, 100, 2) if not is_prime(n)]
    for _ in range(40):
        three = r.sample(primes, 3)
        odd = r.choice(odds)
        out.append(q(2, 'reasoning', 'odd one out', f'Which is the odd one out: {", ".join(map(str, sorted(three + [odd])))}?', odd, three,
                     f'The others are prime; {odd} is not.'))
    for h in range(1, 13):
        for m in (0, 15, 20, 30, 40, 45):
            if r.random() > 0.5:
                continue
            ang = abs(30 * h - 5.5 * m) % 360
            ang = min(ang, 360 - ang)
            out.append(q(3, 'reasoning', 'clocks', f'What is the angle between the hands of a clock at {h}:{m:02d}?', f'{num(ang)}°',
                         [f'{num(x)}°' for x in (abs(30 * h - 6 * m) % 360 if abs(30 * h - 6 * m) % 360 <= 180 else 360 - abs(30 * h - 6 * m) % 360, ang + 15, abs(ang - 7.5), ang + 30, 180 - ang)],
                         f'|30 × {h} − 5.5 × {m}| = {num(ang)}°.'))
    for _ in range(50):
        d0 = r.randrange(7)
        n = r.choice(list(range(10, 400)))
        right = DAYS[(d0 + n) % 7]
        out.append(q(1 if n < 30 else 2, 'reasoning', 'calendar', f'If today is {DAYS[d0]}, what day will it be {n} days from now?', right,
                     [DAYS[(d0 + n + k) % 7] for k in (1, -1, 2, 3)], f'{n} = 7 × {n // 7} + {n % 7}; count {n % 7} on from {DAYS[d0]}.'))
    for a, b, c in [(3, 4, 5), (6, 8, 10), (5, 12, 13), (9, 12, 15), (8, 15, 17), (12, 16, 20), (7, 24, 25), (15, 20, 25)]:
        for first, second in (('north', 'east'), ('south', 'west'), ('east', 'north'), ('west', 'south')):
            out.append(q(2, 'reasoning', 'directions', f'Ravi walks {a} km {first}, then turns and walks {b} km {second}. How far is he from the start?',
                         f'{c} km', [f'{x} km' for x in (a + b, b - a, c + 1, c - 2)], f'√({a}² + {b}²) = {c} km.'))
    for _ in range(40):
        b = r.randint(8, 40)
        d = r.randint(2, 12)
        total = 2 * b + d
        out.append(q(2, 'reasoning', 'ages', f'A is {d} years older than B. Their ages add up to {total}. How old is A?', b + d,
                     [b, b + d + 2, total // 2, b + 2 * d], f'B = ({total} − {d}) ÷ 2 = {b}, so A = {b + d}.'))
    return out


# ---------------------------------------------------------------- english
SYNONYMS = [
    ('Abundant', 'Plentiful'), ('Brief', 'Short'), ('Candid', 'Frank'), ('Diligent', 'Hard-working'), ('Eminent', 'Distinguished'),
    ('Feeble', 'Weak'), ('Gigantic', 'Huge'), ('Hostile', 'Unfriendly'), ('Imitate', 'Copy'), ('Jubilant', 'Joyful'),
    ('Keen', 'Eager'), ('Lethargic', 'Sluggish'), ('Meagre', 'Scanty'), ('Novice', 'Beginner'), ('Obstinate', 'Stubborn'),
    ('Prudent', 'Wise'), ('Quarrel', 'Dispute'), ('Reluctant', 'Unwilling'), ('Scarce', 'Rare'), ('Tranquil', 'Calm'),
    ('Vacant', 'Empty'), ('Wrath', 'Anger'), ('Zeal', 'Enthusiasm'), ('Affluent', 'Wealthy'), ('Benevolent', 'Kind'),
    ('Conceal', 'Hide'), ('Deceive', 'Cheat'), ('Endeavour', 'Attempt'), ('Fragile', 'Delicate'), ('Gloomy', 'Dark'),
    ('Hasty', 'Hurried'), ('Immense', 'Vast'), ('Lucid', 'Clear'), ('Mimic', 'Imitate'), ('Notorious', 'Infamous'),
    ('Ominous', 'Threatening'), ('Placid', 'Peaceful'), ('Rigid', 'Stiff'), ('Shrewd', 'Clever'), ('Timid', 'Shy'),
    ('Valiant', 'Brave'), ('Vigilant', 'Watchful'), ('Ambiguous', 'Unclear'), ('Commence', 'Begin'), ('Dwell', 'Live'),
    ('Exquisite', 'Beautiful'), ('Fortitude', 'Courage'), ('Hazard', 'Danger'), ('Insolent', 'Rude'), ('Lament', 'Mourn'),
    ('Mandatory', 'Compulsory'), ('Opulent', 'Luxurious'), ('Pinnacle', 'Peak'), ('Rectify', 'Correct'), ('Serene', 'Calm'),
    ('Tedious', 'Boring'), ('Verdict', 'Judgement'), ('Abandon', 'Desert'), ('Assist', 'Help'), ('Cordial', 'Friendly'),
    ('Defer', 'Postpone'), ('Eradicate', 'Destroy'), ('Frugal', 'Thrifty'), ('Grievance', 'Complaint'), ('Impede', 'Obstruct'),
    ('Jeopardy', 'Danger'), ('Obsolete', 'Outdated'), ('Proficient', 'Skilled'), ('Ratify', 'Approve'), ('Spurious', 'Fake'),
]
ANTONYMS = [
    ('Ancient', 'Modern'), ('Brave', 'Cowardly'), ('Expand', 'Contract'), ('Generous', 'Stingy'), ('Humble', 'Arrogant'),
    ('Accept', 'Reject'), ('Victory', 'Defeat'), ('Scarce', 'Plentiful'), ('Optimist', 'Pessimist'), ('Artificial', 'Natural'),
    ('Barren', 'Fertile'), ('Cautious', 'Careless'), ('Domestic', 'Foreign'), ('Exterior', 'Interior'), ('Famous', 'Unknown'),
    ('Guilty', 'Innocent'), ('Hollow', 'Solid'), ('Increase', 'Decrease'), ('Junior', 'Senior'), ('Lenient', 'Strict'),
    ('Maximum', 'Minimum'), ('Notice', 'Ignore'), ('Obey', 'Defy'), ('Permanent', 'Temporary'), ('Rigid', 'Flexible'),
    ('Shallow', 'Deep'), ('Transparent', 'Opaque'), ('Voluntary', 'Compulsory'), ('Wisdom', 'Folly'), ('Ascend', 'Descend'),
    ('Benefit', 'Harm'), ('Condemn', 'Praise'), ('Diminish', 'Enlarge'), ('Encourage', 'Discourage'), ('Feeble', 'Strong'),
    ('Gradual', 'Sudden'), ('Hostile', 'Friendly'), ('Import', 'Export'), ('Lethargic', 'Energetic'), ('Major', 'Minor'),
    ('Novice', 'Expert'), ('Prosperity', 'Poverty'), ('Rapid', 'Slow'), ('Sorrow', 'Joy'), ('Tranquil', 'Agitated'),
    ('Vague', 'Precise'), ('Affirm', 'Deny'), ('Abundant', 'Scarce'), ('Conceal', 'Reveal'), ('Dull', 'Bright'),
    ('Fertile', 'Sterile'), ('Genuine', 'Fake'), ('Liberty', 'Slavery'), ('Merit', 'Demerit'), ('Opaque', 'Transparent'),
    ('Polite', 'Rude'), ('Reward', 'Punishment'), ('Superior', 'Inferior'), ('Timid', 'Bold'), ('Vertical', 'Horizontal'),
]
ONE_WORD = [
    ('A person who cannot read or write', 'Illiterate'), ('A life history written by oneself', 'Autobiography'),
    ('A place where birds are kept', 'Aviary'), ('A place where bees are kept', 'Apiary'), ('A place where fish are kept', 'Aquarium'),
    ('One who looks on the bright side', 'Optimist'), ('One who looks on the dark side', 'Pessimist'),
    ('A medicine that kills germs', 'Antiseptic'), ('A person who does not believe in God', 'Atheist'),
    ('A person who believes in God', 'Theist'), ('Something that cannot be seen', 'Invisible'), ('Something that cannot be read', 'Illegible'),
    ('Something that cannot be avoided', 'Inevitable'), ('Something that cannot be cured', 'Incurable'),
    ('A speech made without preparation', 'Extempore'), ('Fear of water', 'Hydrophobia'), ('Fear of heights', 'Acrophobia'),
    ('Fear of closed spaces', 'Claustrophobia'), ('A government by the people', 'Democracy'), ('Rule by one person with total power', 'Dictatorship'),
    ('A person who eats no meat', 'Vegetarian'), ('A person who lives on another', 'Parasite'), ('The study of birds', 'Ornithology'),
    ('The study of insects', 'Entomology'), ('The study of the earth’s crust and rocks', 'Geology'), ('The study of ancient things', 'Archaeology'),
    ('The study of the mind', 'Psychology'), ('A person who loves books', 'Bibliophile'), ('A person who hates mankind', 'Misanthrope'),
    ('A person who loves mankind', 'Philanthropist'), ('One who knows everything', 'Omniscient'), ('One who is present everywhere', 'Omnipresent'),
    ('One who has unlimited power', 'Omnipotent'), ('A word opposite in meaning', 'Antonym'), ('A word with the same meaning', 'Synonym'),
    ('Killing of a king', 'Regicide'), ('Killing of one’s own father', 'Patricide'), ('Killing of an infant', 'Infanticide'),
    ('A list of books', 'Bibliography'), ('A collection of poems', 'Anthology'), ('A doctor for children', 'Paediatrician'),
    ('A doctor for the eyes', 'Ophthalmologist'), ('A doctor for the skin', 'Dermatologist'), ('A doctor for the heart', 'Cardiologist'),
    ('Animals that eat only plants', 'Herbivores'), ('Animals that eat only flesh', 'Carnivores'), ('Animals that eat both plants and flesh', 'Omnivores'),
    ('A period of ten years', 'Decade'), ('A period of a hundred years', 'Century'), ('A period of a thousand years', 'Millennium'),
    ('Yearly celebration of a past event', 'Anniversary'), ('A person who leaves his country to live in another', 'Emigrant'),
    ('A person who speaks two languages', 'Bilingual'),
]
IDIOMS = [
    ('A piece of cake', 'Very easy'), ('Break the ice', 'Start a conversation'), ('Once in a blue moon', 'Very rarely'),
    ('Hit the nail on the head', 'Be exactly right'), ('Spill the beans', 'Reveal a secret'), ('Cry over spilt milk', 'Regret what can’t be undone'),
    ('Burn the midnight oil', 'Work late into the night'), ('A blessing in disguise', 'Something good that seemed bad at first'),
    ('Call it a day', 'Stop working'), ('Bite the bullet', 'Face something hard bravely'), ('Under the weather', 'Feeling ill'),
    ('Beat around the bush', 'Avoid the main point'), ('Cost an arm and a leg', 'Be very expensive'), ('Let the cat out of the bag', 'Reveal a secret by mistake'),
    ('In hot water', 'In trouble'), ('Turn a deaf ear', 'Ignore'), ('Bury the hatchet', 'Make peace'), ('Kill two birds with one stone', 'Do two things with one action'),
    ('A white elephant', 'A costly but useless possession'), ('At the eleventh hour', 'At the last moment'), ('By leaps and bounds', 'Very quickly'),
    ('Face the music', 'Accept the consequences'), ('Hold one’s tongue', 'Keep quiet'), ('In black and white', 'In writing'),
    ('Keep one’s fingers crossed', 'Hope for good luck'), ('Pull someone’s leg', 'Tease someone'), ('Red-letter day', 'A memorable day'),
    ('See eye to eye', 'Agree'), ('Smell a rat', 'Suspect something wrong'), ('Throw in the towel', 'Give up'),
    ('Apple of one’s eye', 'Someone very dear'), ('Add fuel to the fire', 'Make a bad situation worse'), ('A fish out of water', 'Uncomfortable in a new place'),
    ('Head over heels', 'Completely'), ('Lend a hand', 'Help'), ('Over the moon', 'Extremely happy'), ('Steal the show', 'Get the most attention'),
    ('Take with a pinch of salt', 'Not believe fully'), ('The tip of the iceberg', 'A small part of a bigger problem'), ('Hand in glove', 'Very closely connected'),
]
SPELL = ['Accommodate', 'Achieve', 'Address', 'Apparent', 'Argument', 'Beginning', 'Believe', 'Business', 'Calendar', 'Category',
         'Committee', 'Conscience', 'Conscious', 'Definitely', 'Disappoint', 'Embarrass', 'Environment', 'Exaggerate', 'Existence', 'Familiar',
         'February', 'Foreign', 'Government', 'Guarantee', 'Harass', 'Immediately', 'Independent', 'Knowledge', 'Library', 'Maintenance',
         'Necessary', 'Neighbour', 'Noticeable', 'Occasion', 'Occurrence', 'Parliament', 'Possession', 'Privilege', 'Pronunciation', 'Receive',
         'Recommend', 'Reference', 'Restaurant', 'Rhythm', 'Separate', 'Successful', 'Surprise', 'Tomorrow', 'Tongue', 'Until',
         'Vacuum', 'Weird', 'Wednesday', 'Accidentally', 'Acquaintance', 'Commitment', 'Convenience', 'Questionnaire', 'Millennium', 'Entrepreneur']


# Words close enough in meaning that one can't be a wrong option for another.
CLUSTERS = [set(c.split('|')) for c in [
    'Calm|Peaceful|Tranquil|Serene|Placid', 'Danger|Hazard|Jeopardy|Threatening|Ominous', 'Huge|Vast|Gigantic|Immense',
    'Plentiful|Abundant', 'Wise|Clever|Shrewd|Prudent', 'Brave|Courage|Valiant|Fortitude|Bold', 'Copy|Imitate|Mimic',
    'Anger|Wrath', 'Weak|Feeble|Delicate|Fragile', 'Hide|Conceal', 'Unfriendly|Rude|Insolent|Hostile',
    'Kind|Friendly|Cordial|Benevolent|Polite', 'Begin|Commence', 'Destroy|Eradicate', 'Clear|Lucid',
    'Rare|Scarce|Scanty|Meagre', 'Help|Assist', 'Stiff|Rigid|Stubborn|Obstinate|Strict', 'Outdated|Obsolete',
    'Boring|Tedious', 'Postpone|Defer', 'Obstruct|Impede', 'Approve|Ratify', 'Fake|Spurious', 'Joyful|Jubilant',
    'Eager|Keen|Enthusiasm|Zeal', 'Sluggish|Lethargic', 'Wealthy|Affluent|Luxurious|Opulent', 'Hard-working|Diligent|Skilled|Proficient',
    'Shy|Timid', 'Short|Brief', 'Frank|Candid', 'Empty|Vacant', 'Thrifty|Frugal', 'Decrease|Contract|Diminish',
    'Strong|Energetic', 'Enlarge|Expand|Increase', 'Reveal a secret|Reveal a secret by mistake', 'Gloomy|Dark|Dull',
    'Desert|Abandon', 'Beautiful|Exquisite', 'Correct|Rectify', 'Unclear|Ambiguous|Vague', 'Live|Dwell',
]]


def related(a, b):
    return a == b or any(a in c and b in c for c in CLUSTERS)


def misspell(word, r):
    """Plausible wrong spellings: a doubled or undoubled letter, ie/ei swapped, a vowel changed."""
    w = word.lower()
    out = set()
    for i in range(1, len(w)):
        if w[i] == w[i - 1]:
            out.add(w[:i] + w[i + 1:])
        elif w[i] not in 'aeiouy' and r.random() < 0.3:
            out.add(w[:i] + w[i] + w[i:])
    out.add(w.replace('ie', 'ei') if 'ie' in w else w.replace('ei', 'ie'))
    for i, c in enumerate(w):
        if c in 'aeiou' and i > 0:
            for v in 'aeiou':
                if v != c:
                    out.add(w[:i] + v + w[i + 1:])
    out.discard(w)
    return [x.capitalize() for x in out]


def english(r):
    out = []
    try:
        from wordfreq import zipf_frequency
    except ImportError:
        zipf_frequency = None

    def table(rows, level, sub, ask, why, pool):
        for k, v in rows:
            wrong = [x for x in pool if not related(x, v) and not related(x, k)]
            r.shuffle(wrong)
            out.append(q(level, 'english', sub, ask.format(k=k), v, wrong, why.format(k=k, v=v)))

    # Wrong options are synonyms of other words, so they can't fit by accident.
    syn_vals = [v for _, v in SYNONYMS]
    for k, v in SYNONYMS:
        wrong = [x for x in syn_vals if not related(x, v) and not related(x, k)]
        r.shuffle(wrong)
        out.append(q(2, 'english', 'synonyms', f'Choose the word closest in meaning to “{k}”.', v, wrong, f'“{k}” means {v.lower()}.'))
    ant_vals = [v for _, v in ANTONYMS]
    for k, v in ANTONYMS:
        wrong = [x for x in ant_vals if not related(x, v) and not related(x, k)]
        r.shuffle(wrong)
        out.append(q(2, 'english', 'antonyms', f'Choose the word opposite in meaning to “{k}”.', v, wrong, f'The opposite of “{k}” is “{v}”.'))
    table(ONE_WORD, 2, 'one word', 'One word for: {k}', '{k}: {v}.', [v for _, v in ONE_WORD])
    table(IDIOMS, 2, 'idioms', 'What does the idiom “{k}” mean?', '“{k}” means: {v}.', [v for _, v in IDIOMS])
    for w in SPELL:
        wrong = misspell(w, r)
        if zipf_frequency:
            wrong = [x for x in wrong if zipf_frequency(x.lower(), 'en') == 0]
        r.shuffle(wrong)
        out.append(q(3 if len(w) > 9 else 2, 'english', 'spelling', 'Which word is spelt correctly?', w, wrong, f'The right spelling is “{w}”.'))
    return out


# --------------------------------------------------------------------- GK
INVENTIONS = [
    ('Telephone', 'Alexander Graham Bell'), ('Electric bulb', 'Thomas Edison'), ('Radio', 'Guglielmo Marconi'),
    ('Aeroplane', 'Wright brothers'), ('Dynamite', 'Alfred Nobel'),
    ('Steam engine', 'James Watt'), ('Printing press', 'Johannes Gutenberg'), ('Television', 'John Logie Baird'),
    ('World Wide Web', 'Tim Berners-Lee'), ('Polio vaccine', 'Jonas Salk'), ('Gramophone', 'Thomas Edison'),
    ('Diesel engine', 'Rudolf Diesel'),
    ('Rabies vaccine', 'Louis Pasteur'), ('Safety lamp', 'Humphry Davy'), ('Barometer', 'Evangelista Torricelli'),
]
UNITS = [
    ('Force', 'Newton'), ('Energy', 'Joule'), ('Power', 'Watt'), ('Pressure', 'Pascal'), ('Electric current', 'Ampere'),
    ('Electric resistance', 'Ohm'), ('Frequency', 'Hertz'), ('Electric charge', 'Coulomb'), ('Temperature', 'Kelvin'),
    ('Luminous intensity', 'Candela'), ('Amount of substance', 'Mole'), ('Potential difference', 'Volt'),
    ('Magnetic flux', 'Weber'), ('Capacitance', 'Farad'),
]
INSTRUMENTS = [
    ('Barometer', 'Atmospheric pressure'), ('Hygrometer', 'Humidity'), ('Anemometer', 'Wind speed'), ('Seismograph', 'Earthquakes'),
    ('Ammeter', 'Electric current'), ('Lactometer', 'Purity of milk'), ('Odometer', 'Distance travelled by a vehicle'),
    ('Sphygmomanometer', 'Blood pressure'), ('Hydrometer', 'Density of liquids'), ('Pyrometer', 'Very high temperatures'),
    ('Altimeter', 'Altitude'), ('Rain gauge', 'Rainfall'),
]
COMPOUNDS = [
    ('Common salt', 'Sodium chloride'), ('Baking soda', 'Sodium bicarbonate'), ('Washing soda', 'Sodium carbonate'),
    ('Quicklime', 'Calcium oxide'), ('Slaked lime', 'Calcium hydroxide'), ('Plaster of Paris', 'Calcium sulphate hemihydrate'),
    ('Laughing gas', 'Nitrous oxide'), ('Dry ice', 'Solid carbon dioxide'), ('Blue vitriol', 'Copper sulphate'),
    ('Marsh gas', 'Methane'), ('Chalk', 'Calcium carbonate'), ('Caustic soda', 'Sodium hydroxide'),
]
NATIONAL = [
    ('National animal of India', 'Tiger'), ('National bird of India', 'Peacock'), ('National flower of India', 'Lotus'),
    ('National tree of India', 'Banyan'), ('National aquatic animal of India', 'Ganges river dolphin'),
    ('National heritage animal of India', 'Elephant'), ('National fruit of India', 'Mango'),
]
TROPHIES = [
    ('Ranji Trophy', 'Cricket'), ('Duleep Trophy', 'Cricket'), ('Durand Cup', 'Football'), ('Santosh Trophy', 'Football'),
    ('Thomas Cup', 'Badminton'), ('Uber Cup', 'Badminton'), ('Davis Cup', 'Tennis'), ('Ryder Cup', 'Golf'),
    ('Beighton Cup', 'Hockey'), ('Aga Khan Cup', 'Hockey'), ('Stanley Cup', 'Ice hockey'),
]


def gk(r):
    out = []

    def pairs(rows, level, sub, ask, why, reverse=None):
        values = sorted({v for _, v in rows})
        for k, v in rows:
            wrong = [x for x in values if x != v]
            r.shuffle(wrong)
            out.append(q(level, 'gk', sub, ask.format(k=k, v=v), v, wrong, why.format(k=k, v=v)))
        if reverse:
            keys = [k for k, _ in rows]
            for k, v in rows:
                if sum(1 for _, x in rows if x == v) != 1:
                    continue
                wrong = [x for x in keys if x != k]
                r.shuffle(wrong)
                out.append(q(level, 'gk', sub, reverse.format(k=k, v=v), k, wrong, why.format(k=k, v=v)))

    pairs(F.CAPITALS, 1, 'states', 'What is the capital of {k}?', 'The capital of {k} is {v}.', '{v} is the capital of which state?')
    pairs(F.DANCES, 1, 'culture', '{k} is a dance form of which state?', '{k} comes from {v}.')
    pairs(F.PARKS, 2, 'national parks', 'In which state or UT is {k}?', '{k} is in {v}.')
    pairs(F.HERITAGE, 2, 'heritage', 'In which state or UT is “{k}”?', '{k} is in {v}.')
    pairs(F.BOOKS, 2, 'books', 'Who wrote “{k}”?', '“{k}” was written by {v}.', 'Which work did {v} write?')
    pairs(F.MUSICIANS, 1, 'music', 'Which instrument is {k} known for?', '{k}: {v}.', 'Who is famous for the {v}?')
    pairs(F.YEARS, 2, 'history', 'In which year did this happen: {k}?', '{k}: {v}.', 'Which event took place in {v}?')
    pairs(F.ARTICLES, 3, 'polity', 'Which Article of the Constitution deals with this: {k}?', 'Article {v}: {k}.')
    pairs(F.HQ, 2, 'organisations', 'Where is the headquarters of the {k}?', 'The {k} is based in {v}.')
    pairs(F.VITAMINS, 1, 'biology', 'Lack of {k} causes which condition?', 'Lack of {k} causes {v}.', '{v} is caused by a lack of which vitamin?')
    pairs(F.VECTORS, 2, 'biology', 'Which vector spreads {k}?', '{k} is spread by the {v}.')
    pairs(INVENTIONS, 1, 'inventions', 'Who is credited with inventing the {k}?', 'The {k}: {v}.')
    pairs(UNITS, 1, 'physics', 'What is the SI unit of {k}?', 'The SI unit of {k} is the {v}.', '{v} is the SI unit of what?')
    pairs(INSTRUMENTS, 2, 'physics', 'What does a {k} measure?', 'A {k} measures {v}.', 'Which instrument measures this: {v}?')
    pairs(COMPOUNDS, 2, 'chemistry', 'What is the chemical name of {k}?', '{k} is {v}.', '{v} is commonly called what?')
    pairs(NATIONAL, 1, 'national symbols', 'What is the {k}?', 'The {k} is the {v}.')
    pairs(TROPHIES, 1, 'sports', 'The {k} is linked with which sport?', 'The {k} is a {v} trophy.')
    return out


def generate():
    r = rng(71)
    return dedupe(quant(r) + reasoning(r) + english(r) + gk(r))


if __name__ == '__main__':
    from common import write
    import collections
    items = generate()
    print('ssc', write('ssc', items))
    print(collections.Counter(i['topic'].split(':')[0] for i in items), collections.Counter(i['difficulty'] for i in items))
