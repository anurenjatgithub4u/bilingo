"""English grammar and usage reels from word lists and fixed rules: verb
forms, plurals, comparatives, articles, opposites, prepositions, commonly
confused words and spelling. Each list entry is a known-correct form; wrong
answers are the usual learner mistakes."""
from common import dedupe, item, rng

S = 'en'

# base, past, past participle (all standard British/American forms).
IRREGULAR = [
    ('be', 'was', 'been'), ('become', 'became', 'become'), ('begin', 'began', 'begun'), ('bend', 'bent', 'bent'),
    ('bite', 'bit', 'bitten'), ('blow', 'blew', 'blown'), ('break', 'broke', 'broken'), ('bring', 'brought', 'brought'),
    ('build', 'built', 'built'), ('buy', 'bought', 'bought'), ('catch', 'caught', 'caught'), ('choose', 'chose', 'chosen'),
    ('come', 'came', 'come'), ('cost', 'cost', 'cost'), ('cut', 'cut', 'cut'), ('dig', 'dug', 'dug'),
    ('do', 'did', 'done'), ('draw', 'drew', 'drawn'), ('drink', 'drank', 'drunk'), ('drive', 'drove', 'driven'),
    ('eat', 'ate', 'eaten'), ('fall', 'fell', 'fallen'), ('feed', 'fed', 'fed'), ('feel', 'felt', 'felt'),
    ('fight', 'fought', 'fought'), ('find', 'found', 'found'), ('fly', 'flew', 'flown'), ('forget', 'forgot', 'forgotten'),
    ('forgive', 'forgave', 'forgiven'), ('freeze', 'froze', 'frozen'), ('get', 'got', 'got'), ('give', 'gave', 'given'),
    ('go', 'went', 'gone'), ('grow', 'grew', 'grown'), ('hang', 'hung', 'hung'), ('have', 'had', 'had'),
    ('hear', 'heard', 'heard'), ('hide', 'hid', 'hidden'), ('hit', 'hit', 'hit'), ('hold', 'held', 'held'),
    ('hurt', 'hurt', 'hurt'), ('keep', 'kept', 'kept'), ('know', 'knew', 'known'), ('lay', 'laid', 'laid'),
    ('lead', 'led', 'led'), ('leave', 'left', 'left'), ('lend', 'lent', 'lent'), ('let', 'let', 'let'),
    ('lie', 'lay', 'lain'), ('lose', 'lost', 'lost'), ('make', 'made', 'made'), ('mean', 'meant', 'meant'),
    ('meet', 'met', 'met'), ('pay', 'paid', 'paid'), ('put', 'put', 'put'), ('read', 'read', 'read'),
    ('ride', 'rode', 'ridden'), ('ring', 'rang', 'rung'), ('rise', 'rose', 'risen'), ('run', 'ran', 'run'),
    ('say', 'said', 'said'), ('see', 'saw', 'seen'), ('sell', 'sold', 'sold'), ('send', 'sent', 'sent'),
    ('set', 'set', 'set'), ('shake', 'shook', 'shaken'), ('shine', 'shone', 'shone'), ('shoot', 'shot', 'shot'),
    ('show', 'showed', 'shown'), ('shut', 'shut', 'shut'), ('sing', 'sang', 'sung'), ('sink', 'sank', 'sunk'),
    ('sit', 'sat', 'sat'), ('sleep', 'slept', 'slept'), ('speak', 'spoke', 'spoken'), ('spend', 'spent', 'spent'),
    ('stand', 'stood', 'stood'), ('steal', 'stole', 'stolen'), ('stick', 'stuck', 'stuck'), ('sting', 'stung', 'stung'),
    ('strike', 'struck', 'struck'), ('swim', 'swam', 'swum'), ('take', 'took', 'taken'), ('teach', 'taught', 'taught'),
    ('tear', 'tore', 'torn'), ('tell', 'told', 'told'), ('think', 'thought', 'thought'), ('throw', 'threw', 'thrown'),
    ('understand', 'understood', 'understood'), ('wake', 'woke', 'woken'), ('wear', 'wore', 'worn'),
    ('win', 'won', 'won'), ('write', 'wrote', 'written'), ('seek', 'sought', 'sought'), ('swear', 'swore', 'sworn'),
    ('weep', 'wept', 'wept'), ('bleed', 'bled', 'bled'), ('breed', 'bred', 'bred'), ('flee', 'fled', 'fled'),
    ('forbid', 'forbade', 'forbidden'), ('arise', 'arose', 'arisen'), ('bear', 'bore', 'borne'), ('bind', 'bound', 'bound'),
    ('creep', 'crept', 'crept'), ('deal', 'dealt', 'dealt'), ('grind', 'ground', 'ground'), ('kneel', 'knelt', 'knelt'),
    ('quit', 'quit', 'quit'), ('slide', 'slid', 'slid'), ('spin', 'spun', 'spun'), ('split', 'split', 'split'),
    ('spread', 'spread', 'spread'), ('sweep', 'swept', 'swept'), ('swing', 'swung', 'swung'), ('wind', 'wound', 'wound'),
]


def regularish(base):
    """The wrong 'add -ed' guesses learners make."""
    b = base
    out = [b + 'ed' if not b.endswith('e') else b + 'd', b + 'ted' if b.endswith('t') else b + 'en', b]
    return out


SUBJECTS = ['I', 'She', 'They', 'We', 'He', 'My friend', 'Our teacher', 'The children']
PAST_TIME = ['Yesterday', 'Last week', 'Two days ago', 'Last night', 'In 2019']


def irregular(r):
    out = []
    forms = [p for _, p, _ in IRREGULAR] + [pp for _, _, pp in IRREGULAR]
    for base, past, pp in IRREGULAR:
        lvl = 1 if base in ('go', 'eat', 'see', 'come', 'do', 'have', 'make', 'take', 'get', 'give') else 2
        w = regularish(base) + [pp if pp != past else base + 's'] + r.sample(forms, 3)
        out.append(item(S, lvl, 'Grammar', f'What is the past simple of “{base}”?', past, w,
                        f'{base} → {past} → {pp}.', 'grammar:verbs'))
        w2 = regularish(base) + [past if past != pp else base + 'ing'] + r.sample(forms, 3)
        out.append(item(S, lvl + 1 if lvl < 3 else 3, 'Grammar', f'What is the past participle of “{base}”?', pp, w2,
                        f'{base} → {past} → {pp}.', 'grammar:verbs'))
        subj, when = r.choice(SUBJECTS), r.choice(PAST_TIME)
        out.append(item(S, lvl, 'Fill the blank', f'{when}, {subj.lower() if subj != "I" else "I"} ___ ({base}) …',
                        past, [base, base + 's' if not base.endswith('s') else base + 'es', pp if pp != past else base + 'ing'] + regularish(base),
                        f'Past time words take the past simple: {past}.', 'grammar:tenses'))
        subj2 = r.choice(['She has', 'They have', 'I have', 'We have', 'He has'])
        out.append(item(S, 2, 'Fill the blank', f'{subj2} just ___ ({base}) …', pp,
                        [past if past != pp else base + 'ed', base, base + 'ing'] + regularish(base),
                        f'have/has + past participle: {pp}.', 'grammar:tenses'))
    return out


PLURALS = [
    ('child', 'children'), ('man', 'men'), ('woman', 'women'), ('tooth', 'teeth'), ('foot', 'feet'), ('mouse', 'mice'),
    ('goose', 'geese'), ('person', 'people'), ('ox', 'oxen'), ('sheep', 'sheep'), ('fish', 'fish'), ('deer', 'deer'),
    ('box', 'boxes'), ('bus', 'buses'), ('class', 'classes'), ('dish', 'dishes'), ('watch', 'watches'), ('church', 'churches'),
    ('fox', 'foxes'), ('kiss', 'kisses'), ('city', 'cities'), ('baby', 'babies'), ('lady', 'ladies'), ('story', 'stories'),
    ('country', 'countries'), ('party', 'parties'), ('boy', 'boys'), ('day', 'days'), ('key', 'keys'), ('toy', 'toys'),
    ('knife', 'knives'), ('wife', 'wives'), ('life', 'lives'), ('leaf', 'leaves'), ('wolf', 'wolves'), ('half', 'halves'),
    ('shelf', 'shelves'), ('thief', 'thieves'), ('roof', 'roofs'), ('chief', 'chiefs'), ('belief', 'beliefs'),
    ('potato', 'potatoes'), ('tomato', 'tomatoes'), ('hero', 'heroes'), ('echo', 'echoes'), ('photo', 'photos'),
    ('piano', 'pianos'), ('radio', 'radios'), ('zoo', 'zoos'), ('cactus', 'cacti'), ('crisis', 'crises'),
    ('analysis', 'analyses'), ('phenomenon', 'phenomena'), ('criterion', 'criteria'), ('datum', 'data'),
    ('bacterium', 'bacteria'), ('medium', 'media'), ('thesis', 'theses'), ('index', 'indices'), ('appendix', 'appendices'),
    ('nucleus', 'nuclei'), ('fungus', 'fungi'), ('stimulus', 'stimuli'), ('louse', 'lice'), ('dice', 'dice'),
    ('series', 'series'), ('species', 'species'), ('aircraft', 'aircraft'), ('tax', 'taxes'), ('wish', 'wishes'),
    ('glass', 'glasses'), ('match', 'matches'), ('family', 'families'), ('monkey', 'monkeys'), ('valley', 'valleys'),
    ('calf', 'calves'), ('loaf', 'loaves'), ('scarf', 'scarves'), ('cliff', 'cliffs'), ('safe', 'safes'),
]


def plurals(r):
    out = []
    for one, many in PLURALS:
        w = [one + 's', one + 'es', many + 's' if not many.endswith('s') else one,
             one[:-1] + 'ies' if one.endswith('y') else one + 'en', one[:-1] + 'ves' if one.endswith('f') else one + 'i']
        lvl = 1 if many.endswith('s') and len(one) < 6 else 2 if many != one + 's' else 1
        if one in ('cactus', 'crisis', 'analysis', 'phenomenon', 'criterion', 'datum', 'bacterium', 'thesis', 'index',
                   'appendix', 'nucleus', 'fungus', 'stimulus', 'medium'):
            lvl = 3
        out.append(item(S, lvl, 'Grammar', f'What is the plural of “{one}”?', many, w, f'One {one}, two {many}.', 'grammar:plurals'))
    return out


# adjective, comparative, superlative
COMPARE = [
    ('big', 'bigger', 'biggest'), ('small', 'smaller', 'smallest'), ('tall', 'taller', 'tallest'), ('fast', 'faster', 'fastest'),
    ('hot', 'hotter', 'hottest'), ('thin', 'thinner', 'thinnest'), ('fat', 'fatter', 'fattest'), ('sad', 'sadder', 'saddest'),
    ('happy', 'happier', 'happiest'), ('easy', 'easier', 'easiest'), ('busy', 'busier', 'busiest'), ('early', 'earlier', 'earliest'),
    ('heavy', 'heavier', 'heaviest'), ('funny', 'funnier', 'funniest'), ('pretty', 'prettier', 'prettiest'),
    ('large', 'larger', 'largest'), ('nice', 'nicer', 'nicest'), ('safe', 'safer', 'safest'), ('wide', 'wider', 'widest'),
    ('good', 'better', 'best'), ('bad', 'worse', 'worst'), ('far', 'farther', 'farthest'), ('little', 'less', 'least'),
    ('many', 'more', 'most'), ('beautiful', 'more beautiful', 'most beautiful'), ('difficult', 'more difficult', 'most difficult'),
    ('important', 'more important', 'most important'), ('expensive', 'more expensive', 'most expensive'),
    ('interesting', 'more interesting', 'most interesting'), ('careful', 'more careful', 'most careful'),
    ('famous', 'more famous', 'most famous'), ('modern', 'more modern', 'most modern'), ('honest', 'more honest', 'most honest'),
    ('cheap', 'cheaper', 'cheapest'), ('young', 'younger', 'youngest'), ('old', 'older', 'oldest'), ('strong', 'stronger', 'strongest'),
    ('bright', 'brighter', 'brightest'), ('quiet', 'quieter', 'quietest'), ('clean', 'cleaner', 'cleanest'),
    ('dry', 'drier', 'driest'), ('wet', 'wetter', 'wettest'), ('long', 'longer', 'longest'), ('short', 'shorter', 'shortest'),
    ('dangerous', 'more dangerous', 'most dangerous'), ('popular', 'more popular', 'most popular'), ('lazy', 'lazier', 'laziest'),
]


def compare(r):
    out = []
    for adj, comp, sup in COMPARE:
        wc = [adj + 'er', 'more ' + adj, adj + adj[-1] + 'er', 'more ' + comp, sup]
        ws = [adj + 'est', 'most ' + adj, 'the ' + comp, comp, adj + adj[-1] + 'est']
        lvl = 2 if adj in ('good', 'bad', 'far', 'little', 'many') or comp.startswith('more') else 1
        out.append(item(S, lvl, 'Grammar', f'What is the comparative of “{adj}”?', comp, wc, f'{adj} → {comp} → {sup}.', 'grammar:comparatives'))
        out.append(item(S, lvl, 'Grammar', f'What is the superlative of “{adj}”?', sup, ws, f'{adj} → {comp} → {sup}.', 'grammar:comparatives'))
        out.append(item(S, lvl, 'Fill the blank', f'This one is ___ than that one. ({adj})', comp, wc,
                        f'Comparing two things takes the comparative: {comp}.', 'grammar:comparatives'))
    return out


A_AN = [
    ('hour', 'an'), ('honest man', 'an'), ('heir', 'an'), ('honour', 'an'), ('apple', 'an'), ('egg', 'an'), ('idea', 'an'),
    ('orange', 'an'), ('umbrella', 'an'), ('elephant', 'an'), ('island', 'an'), ('old car', 'an'), ('eagle', 'an'),
    ('MP', 'an'), ('X-ray', 'an'), ('FIR', 'an'), ('NGO', 'an'), ('SMS', 'an'), ('L-shaped room', 'an'),
    ('university', 'a'), ('uniform', 'a'), ('unicorn', 'a'), ('European country', 'a'), ('one-way street', 'a'),
    ('useful tool', 'a'), ('user', 'a'), ('house', 'a'), ('horse', 'a'), ('hotel', 'a'), ('book', 'a'), ('dog', 'a'),
    ('UFO', 'a'), ('U-turn', 'a'), ('unique idea', 'a'), ('year', 'a'), ('yellow cap', 'a'), ('once-in-a-lifetime trip', 'a'),
    ('union', 'a'), ('unit', 'a'), ('eucalyptus tree', 'a'), ('herb garden', 'a'), ('history book', 'a'),
    ('hour-long film', 'an'), ('honorary degree', 'an'), ('ice cream', 'an'), ('ant', 'an'), ('owl', 'an'),
    ('unusual name', 'an'), ('uncle', 'an'), ('ugly duckling', 'an'),
]


def articles(r):
    out = []
    for w, a in A_AN:
        tricky = w.split()[0][0] in 'huoeUMXFNSL' or w[0].isupper()
        out.append(item(S, 2 if tricky else 1, 'Grammar', f'Choose the article: ___ {w}', a,
                        ['an' if a == 'a' else 'a', 'the a', 'no article'],
                        'Use “an” before a vowel sound and “a” before a consonant sound.', 'grammar:articles'))
    return out


OPPOSITES = [
    ('ancient', 'modern'), ('generous', 'mean'), ('brave', 'cowardly'), ('accept', 'refuse'), ('arrive', 'depart'),
    ('artificial', 'natural'), ('asleep', 'awake'), ('broad', 'narrow'), ('cheap', 'expensive'), ('cruel', 'kind'),
    ('deep', 'shallow'), ('difficult', 'easy'), ('empty', 'full'), ('entrance', 'exit'), ('expand', 'contract'),
    ('failure', 'success'), ('fake', 'genuine'), ('forget', 'remember'), ('frequent', 'rare'), ('guilty', 'innocent'),
    ('humble', 'proud'), ('import', 'export'), ('increase', 'decrease'), ('inferior', 'superior'), ('maximum', 'minimum'),
    ('noisy', 'quiet'), ('optimist', 'pessimist'), ('permanent', 'temporary'), ('polite', 'rude'), ('profit', 'loss'),
    ('public', 'private'), ('rapid', 'slow'), ('rough', 'smooth'), ('scatter', 'gather'), ('sharp', 'blunt'),
    ('shrink', 'grow'), ('sorrow', 'joy'), ('spend', 'save'), ('strict', 'lenient'), ('thick', 'thin'),
    ('tight', 'loose'), ('victory', 'defeat'), ('visible', 'invisible'), ('wealth', 'poverty'), ('wild', 'tame'),
    ('advance', 'retreat'), ('ascend', 'descend'), ('attack', 'defend'), ('borrow', 'lend'), ('captive', 'free'),
    ('cautious', 'reckless'), ('common', 'rare'), ('confident', 'shy'), ('dawn', 'dusk'), ('include', 'exclude'),
    ('major', 'minor'), ('maximise', 'minimise'), ('mercy', 'cruelty'), ('obey', 'disobey'), ('praise', 'criticise'),
    ('reward', 'punishment'), ('sober', 'drunk'), ('vacant', 'occupied'), ('vertical', 'horizontal'), ('virtue', 'vice'),
    ('arrogant', 'modest'), ('abundant', 'scarce'), ('external', 'internal'), ('fertile', 'barren'), ('hostile', 'friendly'),
]
SYNONYMS = [
    ('begin', 'start'), ('big', 'large'), ('quick', 'fast'), ('smart', 'clever'), ('angry', 'furious'), ('tired', 'exhausted'),
    ('happy', 'cheerful'), ('sad', 'unhappy'), ('rich', 'wealthy'), ('brave', 'courageous'), ('choose', 'select'),
    ('end', 'finish'), ('help', 'assist'), ('buy', 'purchase'), ('show', 'display'), ('ask', 'enquire'), ('hard', 'difficult'),
    ('famous', 'well-known'), ('quiet', 'silent'), ('old', 'elderly'), ('shy', 'timid'), ('wrong', 'incorrect'),
    ('enough', 'sufficient'), ('huge', 'enormous'), ('tiny', 'minute'), ('error', 'mistake'), ('honest', 'truthful'),
    ('rare', 'uncommon'), ('vanish', 'disappear'), ('weak', 'feeble'), ('fix', 'repair'), ('hurry', 'rush'),
    ('gift', 'present'), ('guard', 'protect'), ('kind', 'gentle'), ('look', 'glance'), ('odd', 'strange'),
    ('polite', 'courteous'), ('scared', 'afraid'), ('sure', 'certain'), ('wise', 'sensible'), ('answer', 'reply'),
    ('abandon', 'desert'), ('accurate', 'precise'), ('ample', 'plenty'), ('brief', 'short'), ('candid', 'frank'),
    ('diligent', 'hard-working'), ('eager', 'keen'), ('fragile', 'delicate'), ('genuine', 'authentic'), ('hazard', 'danger'),
    ('imitate', 'copy'), ('obvious', 'clear'), ('reluctant', 'unwilling'), ('vast', 'immense'), ('vacant', 'empty'),
]


def words(r):
    out = []
    opp = {}
    for a, b in OPPOSITES:
        opp.setdefault(a, set()).add(b)
        opp.setdefault(b, set()).add(a)
    syn = {}
    for a, b in SYNONYMS:
        syn.setdefault(a, set()).add(b)
        syn.setdefault(b, set()).add(a)
    opp_all = sorted(opp)
    asked = set()
    for a, b in OPPOSITES:
        for q, ans in ((a, b), (b, a)):
            if q in asked:
                continue
            asked.add(q)
            # Never offer another right answer (or a synonym of the word) as wrong.
            bad = opp[q] | {q} | syn.get(q, set())
            w = [x for x in r.sample(opp_all, 10) if x not in bad]
            out.append(item(S, 2, 'Vocabulary', f'What is the opposite of “{q}”?', ans, w, f'{q} ↔ {ans}.', 'vocabulary:opposites'))
    syn_all = sorted(syn)
    for a, b in SYNONYMS:
        bad = syn[a] | {a} | syn.get(b, set())
        w = [x for x in r.sample(syn_all, 12) if x not in bad]
        if a in opp:
            w.insert(0, sorted(opp[a])[0])
        out.append(item(S, 1 if len(a) <= 5 else 2, 'Vocabulary', f'Which word means the same as “{a}”?', b, w,
                        f'{a} = {b}.', 'vocabulary:synonyms'))
    return out


PREPOSITIONS = [
    ('good ___ maths', 'at'), ('interested ___ music', 'in'), ('afraid ___ dogs', 'of'), ('depend ___ someone', 'on'),
    ('proud ___ your work', 'of'), ('angry ___ the delay', 'about'), ('married ___ a doctor', 'to'), ('listen ___ the radio', 'to'),
    ('wait ___ the bus', 'for'), ('arrive ___ the airport', 'at'), ('arrive ___ London', 'in'), ('fond ___ chocolate', 'of'),
    ('famous ___ its beaches', 'for'), ('similar ___ yours', 'to'), ('different ___ mine', 'from'), ('responsible ___ the team', 'for'),
    ('aware ___ the risk', 'of'), ('capable ___ winning', 'of'), ('keen ___ football', 'on'), ('tired ___ waiting', 'of'),
    ('belong ___ me', 'to'), ('believe ___ yourself', 'in'), ('apologise ___ being late', 'for'), ('succeed ___ an exam', 'in'),
    ('insist ___ paying', 'on'), ('consist ___ three parts', 'of'), ('look forward ___ the trip', 'to'), ('take care ___ a pet', 'of'),
    ('on time vs. ___ time for dinner', 'in'), ('born ___ 2005', 'in'), ('born ___ Monday', 'on'), ('meet ___ 6 o’clock', 'at'),
    ('___ the weekend (British)', 'at'), ('___ night', 'at'), ('___ the morning', 'in'), ('___ 25 December', 'on'),
    ('jealous ___ her success', 'of'), ('prefer tea ___ coffee', 'to'), ('congratulate her ___ the win', 'on'),
    ('accuse him ___ lying', 'of'), ('agree ___ the plan', 'with'), ('agree ___ a person', 'with'),
    ('worried ___ the test', 'about'), ('excited ___ the trip', 'about'), ('full ___ water', 'of'),
    ('rely ___ friends', 'on'), ('suffer ___ a cold', 'from'), ('protect ___ the sun', 'from'), ('divide ___ two groups', 'into'),
    ('translate ___ English', 'into'), ('pay ___ the meal', 'for'), ('search ___ the keys', 'for'), ('laugh ___ a joke', 'at'),
    ('point ___ the map', 'at'), ('think ___ an idea', 'of'), ('dream ___ a holiday', 'of'), ('object ___ the noise', 'to'),
]


def prepositions(r):
    out = []
    pool = ['at', 'in', 'on', 'of', 'for', 'to', 'from', 'with', 'about', 'into', 'by']
    for phrase, p in PREPOSITIONS:
        w = [x for x in pool if x != p]
        r.shuffle(w)
        out.append(item(S, 2, 'Fill the blank', f'Complete: {phrase}', p, w, f'The fixed phrase is “{phrase.replace("___", p)}”.',
                        'grammar:prepositions'))
    return out


CONFUSED = [
    ('___ going to be late. (they)', 'They’re', ['Their', 'There', 'Theirs']),
    ('Put the books over ___.', 'there', ['their', 'they’re', 'theirs']),
    ('The students lost ___ bags.', 'their', ['there', 'they’re', 'thier']),
    ('The dog wagged ___ tail.', 'its', ['it’s', 'its’', 'it is']),
    ('___ raining again.', 'It’s', ['Its', 'Its’', 'It']),
    ('Is this ___ phone?', 'your', ['you’re', 'yours', 'you'])
    , ('___ my best friend.', 'You’re', ['Your', 'Yours', 'You'])
    , ('This tea is ___ hot to drink.', 'too', ['to', 'two', 'tow'])
    , ('I want ___ go home.', 'to', ['too', 'two', 'toe'])
    , ('She is taller ___ her brother.', 'than', ['then', 'that', 'thin'])
    , ('First we ate, ___ we walked.', 'then', ['than', 'that', 'them'])
    , ('The new rule will ___ everyone.', 'affect', ['effect', 'afect', 'affection'])
    , ('The medicine had a strong ___.', 'effect', ['affect', 'efect', 'effort'])
    , ('I don’t know ___ to go.', 'whether', ['weather', 'wether', 'whither'])
    , ('The ___ is sunny today.', 'weather', ['whether', 'wether', 'weathers'])
    , ('Please ___ the report by Friday.', 'review', ['revue', 'reveiw', 'reviewed'])
    , ('___ book is this?', 'Whose', ['Who’s', 'Whom', 'Who'])
    , ('___ coming to the party?', 'Who’s', ['Whose', 'Whom', 'Whos'])
    , ('Can you ___ me your pen?', 'lend', ['borrow', 'lent', 'loan to'])
    , ('May I ___ your umbrella?', 'borrow', ['lend', 'borrowed', 'lent'])
    , ('He gave me good ___.', 'advice', ['advise', 'advices', 'adviced'])
    , ('I ___ you to rest.', 'advise', ['advice', 'advices', 'adviced'])
    , ('She ___ down on the sofa for a nap.', 'lay', ['laid', 'layed', 'lied'])
    , ('There are ___ people than last year.', 'fewer', ['less', 'lesser', 'few'])
    , ('There is ___ water in the jug.', 'less', ['fewer', 'lesser', 'few'])
    , ('I have ___ money left.', 'little', ['few', 'many', 'a few'])
    , ('I have ___ friends here, so I’m not lonely.', 'a few', ['few', 'a little', 'little'])
    , ('How ___ sugar do you want?', 'much', ['many', 'few', 'lot'])
    , ('How ___ apples are there?', 'many', ['much', 'little', 'lot'])
    , ('Please keep ___ while I study.', 'quiet', ['quite', 'quit', 'quietly'])
    , ('The film was ___ good.', 'quite', ['quiet', 'quit', 'quietly'])
    , ('We walked ___ the park.', 'through', ['threw', 'thorough', 'though'])
    , ('He ___ the ball.', 'threw', ['through', 'thrown', 'throwed'])
    , ('She ___ the exam easily.', 'passed', ['past', 'pasted', 'passt'])
    , ('In the ___, people wrote letters.', 'past', ['passed', 'paste', 'pased'])
    , ('I ___ my keys again!', 'lost', ['loose', 'lose', 'losed'])
    , ('These jeans are too ___.', 'loose', ['lose', 'lost', 'loss'])
    , ('Don’t ___ your ticket.', 'lose', ['loose', 'lost', 'loss'])
    , ('I need a sheet of writing ___.', 'paper', ['papper', 'pepar', 'papers of'])
    , ('He ___ his breakfast quickly.', 'ate', ['eight', 'eated', 'eaten'])
]


def confused(r):
    return [item(S, 2, 'Fill the blank', f'Fill the gap: {q}', a, w, f'The right word here is “{a}”.', 'grammar:confusables')
            for q, a, w in CONFUSED]


SPELLING = [
    'accommodate', 'achieve', 'address', 'apparent', 'argument', 'beginning', 'believe', 'business', 'calendar',
    'colleague', 'committee', 'conscience', 'definitely', 'disappear', 'embarrass', 'environment', 'exaggerate',
    'existence', 'familiar', 'foreign', 'government', 'grammar', 'guarantee', 'harass', 'immediately', 'independent',
    'interrupt', 'knowledge', 'library', 'maintenance', 'millennium', 'necessary', 'neighbour', 'noticeable', 'occasion',
    'occurrence', 'possession', 'privilege', 'pronunciation', 'receive', 'recommend', 'restaurant', 'rhythm', 'schedule',
    'separate', 'successful', 'surprise', 'tomorrow', 'until', 'weird', 'wednesday', 'february', 'parliament', 'accidentally',
    'acquire', 'amateur', 'category', 'cemetery', 'conscious', 'discipline', 'fluorescent', 'gauge', 'hierarchy',
    'humorous', 'ignorance', 'judgement', 'leisure', 'liaison', 'medieval', 'mischievous', 'occasionally', 'perseverance',
    'questionnaire', 'referred', 'relevant', 'sincerely', 'threshold', 'vacuum', 'vegetable', 'publicly', 'truly',
]


def misspell(word, r):
    out = set()
    for i in range(len(word) - 1):
        if word[i] == word[i + 1]:
            out.add(word[:i] + word[i + 1:])  # drop a double letter
    for i, ch in enumerate(word):
        if ch in 'cmnrlstp' and (i + 1 >= len(word) or word[i + 1] != ch) and (i == 0 or word[i - 1] != ch):
            out.add(word[:i] + ch + word[i:])  # wrongly double a letter
    if 'ie' in word:
        out.add(word.replace('ie', 'ei', 1))
    if 'ei' in word:
        out.add(word.replace('ei', 'ie', 1))
    for a, b in [('a', 'e'), ('e', 'a'), ('ence', 'ance'), ('ance', 'ence'), ('ible', 'able'), ('able', 'ible'), ('ou', 'o')]:
        if a in word:
            out.add(word.replace(a, b, 1))
    out.discard(word)
    lst = sorted(out)
    r.shuffle(lst)
    return lst


def spelling(r):
    out = []
    for wd in SPELLING:
        shown = wd.capitalize() if wd in ('wednesday', 'february') else wd
        wrong = [m.capitalize() if wd in ('wednesday', 'february') else m for m in misspell(wd, r)]
        out.append(item(S, 3 if len(wd) > 9 else 2, 'Spelling', 'Which spelling is correct?', shown, wrong,
                        f'It is spelled “{shown}”.', 'vocabulary:spelling'))
    return out


THIRD = ['watch', 'go', 'do', 'fix', 'kiss', 'study', 'play', 'carry', 'try', 'push', 'teach', 'wash', 'catch', 'fly',
         'enjoy', 'say', 'have', 'miss', 'relax', 'buzz', 'cry', 'stay', 'finish', 'reach', 'mix', 'hurry', 'worry', 'pay', 'buy', 'guess']


def third_person(v):
    if v == 'have':
        return 'has'
    if v.endswith(('s', 'sh', 'ch', 'x', 'z', 'o')):
        return v + 'es'
    if v.endswith('y') and v[-2] not in 'aeiou':
        return v[:-1] + 'ies'
    return v + 's'


ING = [('run', 'running'), ('swim', 'swimming'), ('sit', 'sitting'), ('stop', 'stopping'), ('get', 'getting'),
       ('make', 'making'), ('write', 'writing'), ('come', 'coming'), ('take', 'taking'), ('ride', 'riding'),
       ('lie', 'lying'), ('die', 'dying'), ('tie', 'tying'), ('play', 'playing'), ('see', 'seeing'), ('agree', 'agreeing'),
       ('begin', 'beginning'), ('travel', 'travelling'), ('open', 'opening'), ('visit', 'visiting'), ('forget', 'forgetting'),
       ('dance', 'dancing'), ('shop', 'shopping'), ('plan', 'planning'), ('cut', 'cutting'), ('study', 'studying'),
       ('drive', 'driving'), ('hit', 'hitting'), ('listen', 'listening'), ('prefer', 'preferring')]


def tenses(r):
    out = []
    for v in THIRD:
        right = third_person(v)
        subj = r.choice(['She', 'He', 'My brother', 'The baby', 'Our cat'])
        w = [v, v + 's', v + 'es', v[:-1] + 'ies' if v.endswith('y') else v + 'ies', v + 'ing']
        out.append(item(S, 1, 'Fill the blank', f'{subj} ___ ({v}) every day.', right, w,
                        f'He/she/it in the present simple: {right}.', 'grammar:tenses'))
    for v, ing in ING:
        w = [v + 'ing', v[:-1] + 'ing' if v.endswith('e') else v + v[-1] + 'ing', v + 'eing' if v.endswith('e') else v + 'ying',
             v[:-2] + 'ing']
        out.append(item(S, 2, 'Spelling', f'How do you spell the -ing form of “{v}”?', ing, w,
                        f'{v} → {ing}.', 'grammar:spelling'))
    return out


def generate():
    r = rng(71)
    out = irregular(r) + plurals(r) + compare(r) + articles(r) + words(r) + prepositions(r) + confused(r) + spelling(r) + tenses(r)
    import gen_english_more
    out += gen_english_more.generate(r)
    return dedupe(out)


if __name__ == '__main__':
    from common import write
    print('en', write('en', generate()))
