"""More English reels: negatives and questions, passives, question tags,
countable nouns, conditionals, since/for, word forms, phrasal verbs, idioms
and one-word substitutions. Combined with gen_english.py into en.json."""
from common import item

from gen_english import COMPARE, IRREGULAR, PLURALS, S, third_person

NEG_SUBJ = ['She didn’t', 'They didn’t', 'I didn’t', 'We didn’t', 'He didn’t']


def negatives(r):
    out = []
    for base, past, pp in IRREGULAR:
        out.append(item(S, 2, 'Fill the blank', f'{r.choice(NEG_SUBJ)} ___ ({base}) it.', base, [past, pp, base + 'ed', base + 's'],
                        'After did/didn’t the verb stays in its base form.', 'grammar:tenses'))
        out.append(item(S, 2, 'Fill the blank', f'Did you ___ ({base}) that yesterday?', base, [past, pp, base + 'ing', base + 's'],
                        'Questions with did take the base form.', 'grammar:tenses'))
        out.append(item(S, 3, 'Fill the blank', f'Complete the passive: “It was ___.” ({base})', pp,
                        [past if past != pp else base + 'ed', base, base + 'ing', base + 's'],
                        'The passive is be + past participle.', 'grammar:passive'))
    return out


# (statement, tag)
TAGS = [
    ('She is coming', 'isn’t she'), ('They are ready', 'aren’t they'), ('He was late', 'wasn’t he'),
    ('You were there', 'weren’t you'), ('It has stopped', 'hasn’t it'), ('We have met', 'haven’t we'),
    ('You can swim', 'can’t you'), ('She will help', 'won’t she'), ('He likes tea', 'doesn’t he'),
    ('They play chess', 'don’t they'), ('You saw it', 'didn’t you'), ('She isn’t here', 'is she'),
    ('They aren’t sure', 'are they'), ('He wasn’t happy', 'was he'), ('You haven’t eaten', 'have you'),
    ('She can’t drive', 'can she'), ('He won’t mind', 'will he'), ('You don’t smoke', 'do you'),
    ('She doesn’t know', 'does she'), ('They didn’t call', 'did they'), ('I am right', 'aren’t I'),
    ('Let’s go', 'shall we'), ('Nobody came', 'did they'), ('Everyone is here', 'aren’t they'),
    ('You should rest', 'shouldn’t you'), ('He must leave', 'mustn’t he'), ('We could try', 'couldn’t we'),
    ('She would agree', 'wouldn’t she'), ('It never rains here', 'does it'), ('You hardly ever cook', 'do you'),
    ('Open the door', 'will you'), ('There is a problem', 'isn’t there'), ('There aren’t any seats', 'are there'),
    ('This is yours', 'isn’t it'), ('Those are new', 'aren’t they'), ('He has a car', 'doesn’t he'),
]


def tags(r):
    pool = [t for _, t in TAGS]
    out = []
    for s, t in TAGS:
        w = [x for x in pool if x != t]
        r.shuffle(w)
        out.append(item(S, 3 if s.startswith(('I am', 'Let', 'Nobody', 'Everyone', 'It never', 'You hardly', 'Open', 'He has a'))
                        else 2, 'Grammar', f'Add the question tag: “{s}, ___?”', t, w,
                        f'The tag is “{t}”.', 'grammar:question tags'))
    return out


COUNTABLE = ['apples', 'books', 'chairs', 'friends', 'eggs', 'students', 'cars', 'tickets', 'questions', 'ideas',
             'coins', 'photos', 'shoes', 'days', 'hours', 'people', 'children', 'trees', 'bottles', 'emails']
UNCOUNTABLE = ['water', 'money', 'sugar', 'rice', 'time', 'information', 'advice', 'furniture', 'milk', 'homework',
               'luggage', 'news', 'traffic', 'bread', 'music', 'work', 'equipment', 'patience', 'research', 'coffee']


def countable(r):
    out = []
    for n in COUNTABLE:
        out.append(item(S, 1, 'Fill the blank', f'How ___ {n} are there?', 'many', ['much', 'little', 'a lot'],
                        f'“{n}” can be counted, so: how many.', 'grammar:countable'))
        out.append(item(S, 2, 'Fill the blank', f'There are only a ___ {n} left.', 'few', ['little', 'much', 'less'],
                        'a few + plural countable noun.', 'grammar:countable'))
    for n in UNCOUNTABLE:
        out.append(item(S, 1 if n in ('water', 'money', 'sugar', 'milk', 'rice') else 2, 'Fill the blank',
                        f'How ___ {n} is there?', 'much', ['many', 'few', 'a lot'],
                        f'“{n}” is uncountable, so: how much.', 'grammar:countable'))
        out.append(item(S, 2, 'Fill the blank', f'There is only a ___ {n} left.', 'little', ['few', 'many', 'fewer'],
                        'a little + uncountable noun.', 'grammar:countable'))
    return out


COND = [('stay', 'home'), ('call', 'you'), ('buy', 'a car'), ('travel', 'abroad'), ('help', 'them'), ('study', 'harder'),
        ('visit', 'my aunt'), ('cook', 'dinner'), ('walk', 'to work'), ('learn', 'German'), ('save', 'more'),
        ('play', 'outside'), ('move', 'to the coast'), ('start', 'a business'), ('watch', 'the match')]


def conditionals(r):
    out = []
    for v, rest in COND:
        out.append(item(S, 2, 'Fill the blank', f'If it rains tomorrow, I ___ ({v}) {rest}.', f'will {v}',
                        [f'would {v}', f'{v}ed' if not v.endswith('e') else f'{v}d', f'would have {v}ed', f'am {v}ing'],
                        'First conditional: if + present, will + verb.', 'grammar:conditionals'))
        out.append(item(S, 3, 'Fill the blank', f'If I had more money, I ___ ({v}) {rest}.', f'would {v}',
                        [f'will {v}', f'would have {v}ed', f'{v}', f'had {v}ed'],
                        'Second conditional: if + past, would + verb.', 'grammar:conditionals'))
    return out


SINCE = ['2015', 'Monday', 'last year', 'I was a child', 'this morning', 'March', 'the summer', 'we met', 'Christmas', '9 a.m.']
FOR = ['ten years', 'two days', 'a week', 'ages', 'a long time', 'three months', 'an hour', 'six weeks', 'five minutes', 'years']


def since_for(r):
    out = []
    for t in SINCE:
        out.append(item(S, 2, 'Fill the blank', f'I have lived here ___ {t}.', 'since', ['for', 'from', 'during'],
                        '“since” + a point in time.', 'grammar:tenses'))
    for t in FOR:
        out.append(item(S, 2, 'Fill the blank', f'I have lived here ___ {t}.', 'for', ['since', 'from', 'during'],
                        '“for” + a length of time.', 'grammar:tenses'))
    return out


NOUNS = [
    ('decide', 'decision'), ('explain', 'explanation'), ('happy', 'happiness'), ('able', 'ability'), ('strong', 'strength'),
    ('long', 'length'), ('wide', 'width'), ('deep', 'depth'), ('high', 'height'), ('grow', 'growth'), ('die', 'death'),
    ('choose', 'choice'), ('succeed', 'success'), ('refuse', 'refusal'), ('arrive', 'arrival'), ('behave', 'behaviour'),
    ('believe', 'belief'), ('lose', 'loss'), ('know', 'knowledge'), ('marry', 'marriage'), ('fail', 'failure'),
    ('please', 'pleasure'), ('weigh', 'weight'), ('prove', 'proof'), ('speak', 'speech'), ('true', 'truth'),
    ('wise', 'wisdom'), ('free', 'freedom'), ('brave', 'bravery'), ('kind', 'kindness'), ('honest', 'honesty'),
    ('poor', 'poverty'), ('curious', 'curiosity'), ('generous', 'generosity'), ('anxious', 'anxiety'), ('angry', 'anger'),
    ('proud', 'pride'), ('hungry', 'hunger'), ('safe', 'safety'), ('warm', 'warmth'), ('young', 'youth'),
    ('bored', 'boredom'), ('improve', 'improvement'), ('develop', 'development'), ('agree', 'agreement'),
    ('discuss', 'discussion'), ('invite', 'invitation'), ('describe', 'description'), ('compete', 'competition'),
    ('introduce', 'introduction'), ('inform', 'information'), ('imagine', 'imagination'), ('organise', 'organisation'),
    ('permit', 'permission'), ('educate', 'education'), ('protect', 'protection'), ('destroy', 'destruction'),
    ('solve', 'solution'), ('perform', 'performance'), ('appear', 'appearance'), ('exist', 'existence'),
    ('differ', 'difference'), ('prefer', 'preference'), ('refer', 'reference'), ('enter', 'entrance'), ('think', 'thought'),
]


def noun_forms(r):
    out = []
    for base, noun in NOUNS:
        stem = base[:-1] if base.endswith('e') else base
        wrong = [base + 'ment', stem + 'tion', base + 'ness', stem + 'ity', base + 'ance', stem + 'al', base + 'ing']
        wrong = [w for w in wrong if w != noun]
        r.shuffle(wrong)
        out.append(item(S, 2 if noun.endswith(('ness', 'ment', 'ion')) else 3, 'Vocabulary', f'What is the noun form of “{base}”?',
                        noun, wrong, f'{base} → {noun}.', 'vocabulary:word forms'))
    return out


PHRASAL = [
    ('give up', 'stop trying'), ('look after', 'take care of'), ('put off', 'postpone'), ('turn down', 'refuse an offer'),
    ('bring up', 'raise a child'), ('run out of', 'have none left'), ('carry on', 'continue'), ('find out', 'discover'),
    ('get over', 'recover from'), ('set off', 'start a journey'), ('call off', 'cancel'), ('take off', 'leave the ground'),
    ('break down', 'stop working'), ('come across', 'find by chance'), ('make up', 'invent a story'),
    ('put up with', 'tolerate'), ('turn up', 'arrive unexpectedly'), ('give in', 'surrender'), ('pick up', 'collect'),
    ('look up', 'search for in a reference'), ('show off', 'boast'), ('get along', 'have a good relationship'),
    ('hold on', 'wait a moment'), ('fill in', 'complete a form'), ('run into', 'meet by chance'),
    ('look down on', 'think you are better than'), ('cut down on', 'reduce'), ('back up', 'support or copy data'),
    ('wake up', 'stop sleeping'), ('put out', 'extinguish'), ('take after', 'resemble a parent'), ('drop out', 'leave a course'),
    ('break up', 'end a relationship'), ('get rid of', 'throw away'), ('look into', 'investigate'), ('sort out', 'solve'),
    ('pass away', 'die'), ('figure out', 'work out the answer'), ('stand for', 'represent'), ('turn into', 'become'),
]


def phrasal(r):
    meanings = [m for _, m in PHRASAL]
    verbs = [p for p, _ in PHRASAL]
    out = []
    for p, m in PHRASAL:
        w = [x for x in meanings if x != m]
        r.shuffle(w)
        out.append(item(S, 2, 'Vocabulary', f'What does “{p}” mean?', m, w, f'“{p}” means {m}.', 'vocabulary:phrasal verbs'))
        w2 = [x for x in verbs if x != p]
        r.shuffle(w2)
        out.append(item(S, 3, 'Vocabulary', f'Which phrasal verb means “{m}”?', p, w2, f'“{p}” means {m}.', 'vocabulary:phrasal verbs'))
    return out


IDIOMS = [
    ('break the ice', 'start a conversation in an awkward situation'), ('a piece of cake', 'something very easy'),
    ('hit the books', 'study hard'), ('under the weather', 'feeling ill'), ('cost an arm and a leg', 'be very expensive'),
    ('let the cat out of the bag', 'reveal a secret'), ('once in a blue moon', 'very rarely'), ('spill the beans', 'tell a secret'),
    ('call it a day', 'stop working for now'), ('on cloud nine', 'very happy'), ('bite off more than you can chew', 'take on too much'),
    ('beat around the bush', 'avoid the main point'), ('hit the nail on the head', 'be exactly right'),
    ('the ball is in your court', 'it is your decision now'), ('burn the midnight oil', 'work late into the night'),
    ('a blessing in disguise', 'a good thing that seemed bad at first'), ('get cold feet', 'become nervous before something'),
    ('see eye to eye', 'agree'), ('add fuel to the fire', 'make a bad situation worse'), ('keep your chin up', 'stay positive'),
    ('miss the boat', 'lose a chance'), ('pull someone’s leg', 'joke with someone'), ('in hot water', 'in trouble'),
    ('the last straw', 'the final problem that makes you give up'), ('cry over spilt milk', 'regret what cannot be changed'),
    ('when pigs fly', 'never'), ('break a leg', 'good luck'), ('cut corners', 'do something badly to save time or money'),
    ('sit on the fence', 'avoid choosing a side'), ('a dime a dozen', 'very common'),
]


def idioms(r):
    means = [m for _, m in IDIOMS]
    out = []
    for i, m in IDIOMS:
        w = [x for x in means if x != m]
        r.shuffle(w)
        out.append(item(S, 3, 'Vocabulary', f'What does “{i}” mean?', m, w, f'“{i}” means {m}.', 'vocabulary:idioms'))
    return out


ONE_WORD = [
    ('A person who cannot read or write', 'illiterate'), ('A place where bees are kept', 'apiary'),
    ('Fear of heights', 'acrophobia'), ('A speech made without preparation', 'extempore'),
    ('A person who loves books', 'bibliophile'), ('Someone who believes there is no God', 'atheist'),
    ('A life story written by the person themselves', 'autobiography'), ('A life story written by someone else', 'biography'),
    ('A word opposite in meaning to another', 'antonym'), ('A word with the same meaning as another', 'synonym'),
    ('A person who eats only plants', 'vegetarian'), ('Animals that eat only plants', 'herbivores'),
    ('Animals that eat only meat', 'carnivores'), ('A place where orphans live', 'orphanage'),
    ('A person who travels on foot', 'pedestrian'), ('A government by the people', 'democracy'),
    ('Rule by one person with total power', 'dictatorship'), ('A doctor who treats children', 'paediatrician'),
    ('A doctor who treats skin', 'dermatologist'), ('A doctor who treats eyes', 'ophthalmologist'),
    ('A doctor who treats the heart', 'cardiologist'), ('A study of the stars and planets', 'astronomy'),
    ('The study of earthquakes', 'seismology'), ('The study of birds', 'ornithology'), ('The study of insects', 'entomology'),
    ('Something that cannot be seen', 'invisible'), ('Something that cannot be read', 'illegible'),
    ('Something that cannot be avoided', 'inevitable'), ('Something that cannot be believed', 'incredible'),
    ('A place where weapons are stored', 'armoury'), ('A place where grain is stored', 'granary'),
    ('A building where films are shown', 'cinema'), ('A person who gives up their country', 'expatriate'),
    ('One who is new to a job or activity', 'novice'), ('A person who lives alone and avoids others', 'recluse'),
    ('A group of ships', 'fleet'), ('A group of wolves', 'pack'), ('A group of lions', 'pride'), ('A group of fish', 'shoal'),
    ('A group of birds flying together', 'flock'), ('Lasting for a short time', 'temporary'), ('Lasting forever', 'eternal'),
    ('Happening every year', 'annual'), ('Happening every two years', 'biennial'), ('A period of ten years', 'decade'),
    ('A period of a hundred years', 'century'), ('A period of a thousand years', 'millennium'),
    ('Fear of closed spaces', 'claustrophobia'), ('Fear of water', 'hydrophobia'), ('A person who hates people', 'misanthrope'),
]


def one_word(r):
    ans = [a for _, a in ONE_WORD]
    out = []
    for q, a in ONE_WORD:
        w = [x for x in ans if x != a]
        r.shuffle(w)
        out.append(item(S, 3, 'Vocabulary', f'One word for: {q.lower()}', a, w, f'{q}: {a}.', 'vocabulary:one-word'))
    return out


SING = ['The dog', 'My sister', 'The teacher', 'Our neighbour', 'The baby', 'This machine', 'The bus', 'My father',
        'The shop', 'Everyone', 'The river', 'Each student', 'The team captain', 'Our cat', 'The sun']
PLUR = ['The dogs', 'My sisters', 'The teachers', 'Our neighbours', 'The children', 'These machines', 'The buses',
        'My parents', 'The shops', 'People', 'Many students', 'The players', 'Our cats', 'Birds', 'The workers']
VERBS = ['bark', 'work', 'play', 'study', 'watch', 'go', 'wash', 'fix', 'carry', 'try', 'finish', 'enjoy', 'teach',
         'catch', 'miss', 'push', 'fly', 'cry', 'stay', 'relax']


def agreement(r):
    out = []
    for subj in SING:
        for v in r.sample(VERBS, 10):
            out.append(item(S, 1, 'Fill the blank', f'{subj} ___ ({v}) every day.', third_person(v),
                            [v, v + 'ing', v + 'ed' if not v.endswith('y') else v[:-1] + 'ied', 'is ' + v],
                            'A singular subject takes -s in the present simple.', 'grammar:agreement'))
    for subj in PLUR:
        for v in r.sample(VERBS, 10):
            out.append(item(S, 1, 'Fill the blank', f'{subj} ___ ({v}) every day.', v,
                            [third_person(v), v + 'ing', 'is ' + v, v + 'ed' if not v.endswith('y') else v[:-1] + 'ied'],
                            'A plural subject takes the base form.', 'grammar:agreement'))
    return out


ING_VERBS = [('cook', 'cooking'), ('run', 'running'), ('swim', 'swimming'), ('write', 'writing'), ('sleep', 'sleeping'),
             ('read', 'reading'), ('dance', 'dancing'), ('drive', 'driving'), ('shop', 'shopping'), ('sit', 'sitting'),
             ('study', 'studying'), ('lie', 'lying'), ('play', 'playing'), ('watch', 'watching'), ('talk', 'talking')]


def continuous(r):
    out = []
    for v, ing in ING_VERBS:
        for subj, aux in [('she', 'was'), ('they', 'were'), ('I', 'was'), ('we', 'were')]:
            out.append(item(S, 2, 'Fill the blank', f'When the phone rang, {subj} ___ ({v}).', f'{aux} {ing}',
                            [f'{"were" if aux == "was" else "was"} {ing}', f'{aux} {v}', f'is {ing}', f'{v}ed' if not v.endswith('e') else f'{v}d'],
                            'An action in progress in the past: was/were + -ing.', 'grammar:tenses'))
        for subj, aux in [('Look! She', 'is'), ('Listen! They', 'are'), ('Right now I', 'am'), ('At the moment we', 'are')]:
            out.append(item(S, 1, 'Fill the blank', f'{subj} ___ ({v}).', f'{aux} {ing}',
                            [f'{v}s' if not v.endswith(('s', 'h')) else f'{v}es', f'{aux} {v}', f'was {ing}' if aux != 'am' else f'is {ing}', ing],
                            'Happening now: am/is/are + -ing.', 'grammar:tenses'))
    return out


def reverse_forms(r):
    out = []
    bases = [b for b, _, _ in IRREGULAR]
    form_owners = {}
    for b, p, pp in IRREGULAR:
        for f in {p, pp}:
            form_owners.setdefault(f, set()).add(b)
    for b, p, pp in IRREGULAR:
        if p == b or p in bases or len(form_owners[p]) != 1:
            continue
        w = [x for x in r.sample(bases, 6) if x != b]
        out.append(item(S, 2, 'Grammar', f'“{p}” is the past simple of which verb?', b, w, f'{b} → {p}.', 'grammar:verbs'))
    singulars = [o for o, _ in PLURALS]
    for one, many in PLURALS:
        if many == one:
            continue
        w = [x for x in r.sample(singulars, 6) if x != one] + [many[:-1], many + 's']
        out.append(item(S, 2, 'Grammar', f'What is the singular of “{many}”?', one, w, f'One {one}, two {many}.', 'grammar:plurals'))
    for adj, comp, sup in COMPARE:
        out.append(item(S, 2, 'Fill the blank', f'She is the ___ in her class. ({adj})', sup,
                        [comp, 'most ' + adj if not sup.startswith('most') else adj + 'est', adj, 'more ' + adj if not comp.startswith('more') else adj + 'er'],
                        f'Comparing with a whole group takes the superlative: {sup}.', 'grammar:comparatives'))
    return out


def generate(r):
    return (agreement(r) + continuous(r) + reverse_forms(r) + negatives(r) + tags(r) + countable(r) + conditionals(r) + since_for(r) + noun_forms(r) + phrasal(r)
            + idioms(r) + one_word(r))
