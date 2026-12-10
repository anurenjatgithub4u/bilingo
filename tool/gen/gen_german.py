"""German reels from fixed rules and checked word lists: numbers, everyday
vocabulary with der/die/das, present-tense conjugation, the Perfekt,
accusative and dative articles, kein, and noun plurals (from the app's own
german_plurals.json)."""
import json

from common import ROOT, dedupe, item, rng

S = 'de'

ONES = ['', 'eins', 'zwei', 'drei', 'vier', 'fünf', 'sechs', 'sieben', 'acht', 'neun']
TEENS = ['zehn', 'elf', 'zwölf', 'dreizehn', 'vierzehn', 'fünfzehn', 'sechzehn', 'siebzehn', 'achtzehn', 'neunzehn']
TENS = ['', '', 'zwanzig', 'dreißig', 'vierzig', 'fünfzig', 'sechzig', 'siebzig', 'achtzig', 'neunzig']


def under100(n):
    if n < 10:
        return ONES[n]
    if n < 20:
        return TEENS[n - 10]
    t, o = divmod(n, 10)
    if o == 0:
        return TENS[t]
    unit = 'ein' if o == 1 else ONES[o]
    return f'{unit}und{TENS[t]}'


def de_num(n):
    """German words for 1–999 (100–199 written as hundert…)."""
    h, rest = divmod(n, 100)
    if h == 0:
        return under100(n)
    head = 'hundert' if h == 1 else ONES[h] + 'hundert'
    return head + (under100(rest) if rest else '')


def wrong_nums(n):
    """Typical slips: units and tens swapped, a neighbour, the wrong -zig/-zehn."""
    w = set()
    t, o = divmod(n % 100, 10)
    if t >= 2 and o:
        w.add(de_num(n - n % 100 + o * 10 + t) if o * 10 + t < 100 and o >= 2 else de_num(max(1, n - 1)))
        w.add(de_num(n - n % 100) + 'und' + ONES[o] if n >= 100 else TENS[t] + 'und' + ONES[o])
    w.add(de_num(n + 1) if n < 999 else de_num(n - 2))
    w.add(de_num(n - 1) if n > 1 else de_num(3))
    s = de_num(n)
    w.add(s.replace('sechzehn', 'sechszehn').replace('siebzehn', 'siebenzehn').replace('dreißig', 'dreizig')
          .replace('sechzig', 'sechszig').replace('siebzig', 'siebenzig'))
    w.add(de_num(n + 10) if n + 10 <= 999 else de_num(n - 10))
    w.discard(s)
    return sorted(w)


def numbers(r):
    out = []
    picks = sorted(set(list(range(1, 100)) + r.sample(range(100, 1000), 220)))
    for n in picks:
        words = de_num(n)
        lvl = 1 if n < 20 else 2 if n < 100 else 3
        out.append(item(S, lvl, 'Numbers', f'How do you write {n} in German?', words, wrong_nums(n),
                        f'{n} = {words}.', 'numbers:writing'))
        out.append(item(S, lvl, 'Numbers', f'What number is “{words}”?', str(n),
                        [str(x) for x in (n + 1, n - 1 if n > 1 else n + 2, (n % 10) * 10 + n // 10 % 10 + n // 100 * 100, n + 10)],
                        f'{words} = {n}.', 'numbers:reading'))
    return out


# (article, noun, English)
NOUNS = [
    ('der', 'Vater', 'father'), ('die', 'Mutter', 'mother'), ('der', 'Bruder', 'brother'), ('die', 'Schwester', 'sister'),
    ('der', 'Sohn', 'son'), ('die', 'Tochter', 'daughter'), ('der', 'Onkel', 'uncle'), ('die', 'Tante', 'aunt'),
    ('der', 'Großvater', 'grandfather'), ('die', 'Großmutter', 'grandmother'), ('das', 'Kind', 'child'),
    ('die', 'Familie', 'family'), ('der', 'Nachbar', 'neighbour'),
    ('der', 'Kopf', 'head'), ('das', 'Auge', 'eye'), ('das', 'Ohr', 'ear'), ('die', 'Nase', 'nose'), ('der', 'Mund', 'mouth'),
    ('der', 'Zahn', 'tooth'), ('die', 'Hand', 'hand'), ('der', 'Arm', 'arm'), ('das', 'Bein', 'leg'), ('der', 'Fuß', 'foot'),
    ('das', 'Herz', 'heart'), ('der', 'Rücken', 'back'), ('der', 'Bauch', 'belly'), ('das', 'Haar', 'hair'),
    ('der', 'Finger', 'finger'), ('das', 'Knie', 'knee'), ('der', 'Hals', 'neck'), ('die', 'Schulter', 'shoulder'),
    ('das', 'Brot', 'bread'), ('die', 'Butter', 'butter'), ('der', 'Käse', 'cheese'), ('das', 'Ei', 'egg'),
    ('der', 'Apfel', 'apple'), ('die', 'Banane', 'banana'), ('die', 'Kartoffel', 'potato'), ('die', 'Tomate', 'tomato'),
    ('der', 'Reis', 'rice'), ('das', 'Fleisch', 'meat'), ('der', 'Fisch', 'fish'), ('das', 'Gemüse', 'vegetables'),
    ('das', 'Obst', 'fruit'), ('der', 'Zucker', 'sugar'), ('das', 'Salz', 'salt'), ('die', 'Suppe', 'soup'),
    ('der', 'Kuchen', 'cake'), ('die', 'Wurst', 'sausage'), ('die', 'Milch', 'milk'), ('das', 'Wasser', 'water'),
    ('der', 'Kaffee', 'coffee'), ('der', 'Tee', 'tea'), ('der', 'Saft', 'juice'), ('der', 'Wein', 'wine'),
    ('die', 'Schokolade', 'chocolate'), ('die', 'Zwiebel', 'onion'), ('die', 'Karotte', 'carrot'),
    ('die', 'Erdbeere', 'strawberry'), ('die', 'Kirsche', 'cherry'), ('die', 'Birne', 'pear'), ('die', 'Zitrone', 'lemon'),
    ('das', 'Frühstück', 'breakfast'), ('das', 'Mittagessen', 'lunch'), ('das', 'Abendessen', 'dinner'),
    ('der', 'Hund', 'dog'), ('die', 'Katze', 'cat'), ('das', 'Pferd', 'horse'), ('die', 'Kuh', 'cow'), ('das', 'Schwein', 'pig'),
    ('das', 'Schaf', 'sheep'), ('die', 'Maus', 'mouse'), ('der', 'Vogel', 'bird'), ('die', 'Ente', 'duck'),
    ('das', 'Huhn', 'chicken'), ('der', 'Bär', 'bear'), ('der', 'Löwe', 'lion'), ('der', 'Elefant', 'elephant'),
    ('die', 'Schlange', 'snake'), ('der', 'Affe', 'monkey'), ('der', 'Wolf', 'wolf'), ('der', 'Fuchs', 'fox'),
    ('das', 'Kaninchen', 'rabbit'), ('die', 'Biene', 'bee'), ('die', 'Spinne', 'spider'), ('der', 'Frosch', 'frog'),
    ('der', 'Hai', 'shark'), ('der', 'Wal', 'whale'),
    ('das', 'Haus', 'house'), ('die', 'Wohnung', 'flat'), ('das', 'Zimmer', 'room'), ('die', 'Küche', 'kitchen'),
    ('das', 'Bad', 'bathroom'), ('das', 'Schlafzimmer', 'bedroom'), ('der', 'Garten', 'garden'), ('die', 'Tür', 'door'),
    ('das', 'Fenster', 'window'), ('der', 'Tisch', 'table'), ('der', 'Stuhl', 'chair'), ('das', 'Bett', 'bed'),
    ('das', 'Sofa', 'sofa'), ('der', 'Schrank', 'cupboard'), ('die', 'Lampe', 'lamp'), ('der', 'Spiegel', 'mirror'),
    ('der', 'Teppich', 'carpet'), ('das', 'Dach', 'roof'), ('die', 'Treppe', 'stairs'), ('der', 'Kühlschrank', 'fridge'),
    ('die', 'Wand', 'wall'), ('der', 'Boden', 'floor'), ('der', 'Schlüssel', 'key'),
    ('das', 'Hemd', 'shirt'), ('die', 'Hose', 'trousers'), ('das', 'Kleid', 'dress'), ('der', 'Rock', 'skirt'),
    ('die', 'Jacke', 'jacket'), ('der', 'Mantel', 'coat'), ('der', 'Schuh', 'shoe'), ('die', 'Socke', 'sock'),
    ('der', 'Hut', 'hat'), ('der', 'Pullover', 'jumper'), ('die', 'Brille', 'glasses'), ('die', 'Tasche', 'bag'),
    ('der', 'Gürtel', 'belt'), ('der', 'Schal', 'scarf'), ('der', 'Handschuh', 'glove'),
    ('die', 'Schule', 'school'), ('der', 'Lehrer', 'teacher'), ('das', 'Buch', 'book'), ('das', 'Heft', 'exercise book'),
    ('der', 'Bleistift', 'pencil'), ('der', 'Kugelschreiber', 'pen'), ('das', 'Papier', 'paper'), ('die', 'Tafel', 'board'),
    ('die', 'Klasse', 'class'), ('die', 'Prüfung', 'exam'), ('die', 'Hausaufgabe', 'homework'), ('das', 'Wörterbuch', 'dictionary'),
    ('der', 'Rucksack', 'backpack'), ('die', 'Uhr', 'clock'), ('der', 'Computer', 'computer'), ('die', 'Universität', 'university'),
    ('die', 'Frage', 'question'), ('die', 'Antwort', 'answer'),
    ('die', 'Stadt', 'town'), ('das', 'Dorf', 'village'), ('die', 'Straße', 'street'), ('der', 'Platz', 'square'),
    ('die', 'Kirche', 'church'), ('das', 'Krankenhaus', 'hospital'), ('die', 'Apotheke', 'pharmacy'), ('die', 'Bank', 'bank'),
    ('die', 'Post', 'post office'), ('der', 'Bahnhof', 'station'), ('der', 'Flughafen', 'airport'), ('das', 'Hotel', 'hotel'),
    ('das', 'Restaurant', 'restaurant'), ('der', 'Supermarkt', 'supermarket'), ('der', 'Markt', 'market'),
    ('das', 'Kino', 'cinema'), ('das', 'Museum', 'museum'), ('die', 'Bibliothek', 'library'), ('der', 'Park', 'park'),
    ('die', 'Brücke', 'bridge'), ('das', 'Rathaus', 'town hall'), ('das', 'Geschäft', 'shop'),
    ('das', 'Auto', 'car'), ('der', 'Bus', 'bus'), ('der', 'Zug', 'train'), ('das', 'Fahrrad', 'bicycle'),
    ('das', 'Flugzeug', 'aeroplane'), ('das', 'Schiff', 'ship'), ('das', 'Boot', 'boat'), ('das', 'Taxi', 'taxi'),
    ('das', 'Motorrad', 'motorbike'), ('die', 'Straßenbahn', 'tram'), ('die', 'Fahrkarte', 'ticket'),
    ('der', 'Baum', 'tree'), ('die', 'Blume', 'flower'), ('der', 'Wald', 'forest'), ('der', 'Berg', 'mountain'),
    ('der', 'Fluss', 'river'), ('das', 'Meer', 'sea'), ('der', 'Strand', 'beach'), ('die', 'Insel', 'island'),
    ('der', 'Himmel', 'sky'), ('die', 'Sonne', 'sun'), ('der', 'Mond', 'moon'), ('der', 'Stern', 'star'),
    ('das', 'Gras', 'grass'), ('der', 'Stein', 'stone'), ('die', 'Erde', 'earth'), ('das', 'Feuer', 'fire'),
    ('die', 'Luft', 'air'), ('das', 'Tal', 'valley'), ('die', 'Wüste', 'desert'),
    ('der', 'Regen', 'rain'), ('der', 'Schnee', 'snow'), ('der', 'Wind', 'wind'), ('die', 'Wolke', 'cloud'),
    ('das', 'Gewitter', 'thunderstorm'), ('der', 'Nebel', 'fog'), ('das', 'Wetter', 'weather'),
    ('der', 'Tag', 'day'), ('die', 'Woche', 'week'), ('der', 'Monat', 'month'), ('das', 'Jahr', 'year'),
    ('die', 'Stunde', 'hour'), ('die', 'Minute', 'minute'), ('der', 'Abend', 'evening'), ('die', 'Nacht', 'night'),
    ('das', 'Wochenende', 'weekend'), ('der', 'Geburtstag', 'birthday'), ('der', 'Urlaub', 'holiday'), ('die', 'Zeit', 'time'),
    ('der', 'Montag', 'Monday'), ('der', 'Dienstag', 'Tuesday'), ('der', 'Mittwoch', 'Wednesday'), ('der', 'Donnerstag', 'Thursday'),
    ('der', 'Freitag', 'Friday'), ('der', 'Samstag', 'Saturday'), ('der', 'Sonntag', 'Sunday'),
    ('der', 'Januar', 'January'), ('der', 'Februar', 'February'), ('der', 'März', 'March'), ('der', 'April', 'April'),
    ('der', 'Mai', 'May'), ('der', 'Juni', 'June'), ('der', 'Juli', 'July'), ('der', 'August', 'August'),
    ('der', 'September', 'September'), ('der', 'Oktober', 'October'), ('der', 'November', 'November'), ('der', 'Dezember', 'December'),
    ('der', 'Frühling', 'spring'), ('der', 'Sommer', 'summer'), ('der', 'Herbst', 'autumn'), ('der', 'Winter', 'winter'),
    ('der', 'Arzt', 'doctor'), ('der', 'Koch', 'cook'), ('der', 'Bäcker', 'baker'), ('der', 'Kellner', 'waiter'),
    ('der', 'Ingenieur', 'engineer'), ('der', 'Bauer', 'farmer'), ('der', 'Anwalt', 'lawyer'), ('der', 'Zahnarzt', 'dentist'),
    ('der', 'Sänger', 'singer'), ('der', 'Maler', 'painter'), ('der', 'Polizist', 'police officer'),
    ('das', 'Geld', 'money'), ('die', 'Arbeit', 'work'), ('das', 'Spiel', 'game'), ('die', 'Musik', 'music'),
    ('das', 'Lied', 'song'), ('der', 'Film', 'film'), ('das', 'Bild', 'picture'), ('das', 'Telefon', 'telephone'),
    ('das', 'Handy', 'mobile phone'), ('der', 'Brief', 'letter'), ('die', 'Zeitung', 'newspaper'), ('die', 'Farbe', 'colour'),
    ('die', 'Sprache', 'language'), ('das', 'Land', 'country'), ('die', 'Welt', 'world'), ('der', 'Name', 'name'),
    ('die', 'Idee', 'idea'), ('das', 'Problem', 'problem'), ('die', 'Liebe', 'love'), ('die', 'Hilfe', 'help'),
    ('der', 'Ball', 'ball'), ('das', 'Geschenk', 'present'), ('die', 'Reise', 'journey'),
]

ADJ = [('groß', 'big'), ('klein', 'small'), ('alt', 'old'), ('jung', 'young'), ('neu', 'new'), ('gut', 'good'),
       ('schlecht', 'bad'), ('schön', 'beautiful'), ('hässlich', 'ugly'), ('schnell', 'fast'), ('langsam', 'slow'),
       ('heiß', 'hot'), ('kalt', 'cold'), ('warm', 'warm'), ('lang', 'long'), ('kurz', 'short'), ('teuer', 'expensive'),
       ('billig', 'cheap'), ('einfach', 'easy'), ('schwierig', 'difficult'), ('voll', 'full'), ('leer', 'empty'),
       ('glücklich', 'happy'), ('traurig', 'sad'), ('müde', 'tired'), ('krank', 'ill'), ('gesund', 'healthy'),
       ('laut', 'loud'), ('leise', 'quiet'), ('hell', 'bright'), ('dunkel', 'dark'), ('reich', 'rich'), ('arm', 'poor'),
       ('stark', 'strong'), ('schwach', 'weak'), ('früh', 'early'), ('spät', 'late'), ('richtig', 'correct'),
       ('falsch', 'wrong'), ('offen', 'open'), ('geschlossen', 'closed'), ('sauber', 'clean'), ('schmutzig', 'dirty'),
       ('freundlich', 'friendly'), ('wichtig', 'important'), ('interessant', 'interesting'), ('langweilig', 'boring'),
       ('lecker', 'tasty'), ('süß', 'sweet'), ('sauer', 'sour'), ('nah', 'near'), ('weit', 'far'), ('dünn', 'thin'),
       ('rot', 'red'), ('blau', 'blue'), ('grün', 'green'), ('gelb', 'yellow'), ('schwarz', 'black'), ('weiß', 'white'),
       ('grau', 'grey'), ('braun', 'brown')]
OPP = [('groß', 'klein'), ('alt', 'jung'), ('alt', 'neu'), ('gut', 'schlecht'), ('schön', 'hässlich'),
       ('schnell', 'langsam'), ('heiß', 'kalt'), ('lang', 'kurz'), ('teuer', 'billig'), ('voll', 'leer'),
       ('glücklich', 'traurig'), ('laut', 'leise'), ('hell', 'dunkel'), ('reich', 'arm'), ('stark', 'schwach'),
       ('früh', 'spät'), ('richtig', 'falsch'), ('offen', 'geschlossen'), ('sauber', 'schmutzig'),
       ('interessant', 'langweilig'), ('nah', 'weit'), ('gesund', 'krank'), ('einfach', 'schwierig'), ('süß', 'sauer'),
       ('schwarz', 'weiß')]


def vocab(r):
    out = []
    en_all = [e for _, _, e in NOUNS]
    de_all = [f'{a} {n}' for a, n, _ in NOUNS]
    seen_en = {}
    for a, n, e in NOUNS:
        seen_en.setdefault(e, []).append(f'{a} {n}')
    for a, n, e in NOUNS:
        de = f'{a} {n}'
        lvl = 1 if len(n) <= 5 else 2
        if len(seen_en[e]) == 1:
            w = [x for x in r.sample(de_all, 8) if x != de]
            # The right noun with the wrong article is the classic slip.
            w.insert(0, f'{"die" if a != "die" else "der"} {n}')
            out.append(item(S, lvl, 'Vocabulary', f'What is “{e}” in German?', de, w, f'{e} = {de}.', 'vocabulary:words'))
        w = [x for x in r.sample(en_all, 8) if x != e]
        out.append(item(S, lvl, 'Vocabulary', f'What does “{de}” mean?', e, w, f'{de} = {e}.', 'vocabulary:words'))
        others = [x for x in ('der', 'die', 'das') if x != a]
        out.append(item(S, 2, 'der/die/das', f'Which article goes with “{n}”?', a, others + ['den'],
                        f'It is {de}.', 'grammar:articles'))
    adj_en = [e for _, e in ADJ]
    adj_de = [d for d, _ in ADJ]
    for d, e in ADJ:
        out.append(item(S, 1, 'Vocabulary', f'What does “{d}” mean?', e, [x for x in r.sample(adj_en, 8) if x != e],
                        f'{d} = {e}.', 'vocabulary:adjectives'))
        out.append(item(S, 1, 'Vocabulary', f'What is “{e}” in German?', d, [x for x in r.sample(adj_de, 8) if x != d],
                        f'{e} = {d}.', 'vocabulary:adjectives'))
    opp = {}
    for a, b in OPP:
        opp.setdefault(a, set()).add(b)
        opp.setdefault(b, set()).add(a)
    for word, ans in opp.items():
        for a in sorted(ans):
            w = [x for x in r.sample(adj_de, 10) if x not in ans and x != word]
            out.append(item(S, 2, 'Vocabulary', f'What is the opposite of “{word}”?', a, w, f'{word} ↔ {a}.', 'vocabulary:opposites'))
            break  # one question per word: the first listed opposite
    return out


# infinitive, English
REGULAR = [('machen', 'make'), ('spielen', 'play'), ('lernen', 'learn'), ('kaufen', 'buy'), ('wohnen', 'live'),
           ('arbeiten', 'work'), ('sagen', 'say'), ('fragen', 'ask'), ('hören', 'hear'), ('kochen', 'cook'),
           ('lachen', 'laugh'), ('lieben', 'love'), ('brauchen', 'need'), ('glauben', 'believe'), ('suchen', 'look for'),
           ('besuchen', 'visit'), ('bezahlen', 'pay'), ('erklären', 'explain'), ('hoffen', 'hope'), ('holen', 'fetch'),
           ('kosten', 'cost'), ('öffnen', 'open'), ('reisen', 'travel'), ('schicken', 'send'), ('tanzen', 'dance'),
           ('träumen', 'dream'), ('warten', 'wait'), ('zeigen', 'show'), ('antworten', 'answer'), ('bauen', 'build'),
           ('danken', 'thank'), ('fühlen', 'feel'), ('gehören', 'belong'), ('malen', 'paint'), ('putzen', 'clean'),
           ('schmecken', 'taste'), ('studieren', 'study'), ('telefonieren', 'phone'), ('üben', 'practise'),
           ('weinen', 'cry'), ('zählen', 'count'), ('baden', 'bathe'), ('heiraten', 'marry'), ('packen', 'pack'),
           ('parken', 'park'), ('wünschen', 'wish'), ('küssen', 'kiss'), ('grüßen', 'greet'), ('heißen', 'be called'),
           ('rechnen', 'calculate'), ('finden', 'find'), ('trinken', 'drink'), ('schreiben', 'write'), ('kommen', 'come'),
           ('gehen', 'go'), ('bleiben', 'stay'), ('singen', 'sing'), ('schwimmen', 'swim'), ('stehen', 'stand'),
           ('verstehen', 'understand')]
STRONG = {  # du, er (ich/wir/ihr/sie follow the stem)
    'fahren': ('fährst', 'fährt', 'drive'), 'schlafen': ('schläfst', 'schläft', 'sleep'), 'tragen': ('trägst', 'trägt', 'carry'),
    'waschen': ('wäschst', 'wäscht', 'wash'), 'laufen': ('läufst', 'läuft', 'run'), 'fallen': ('fällst', 'fällt', 'fall'),
    'halten': ('hältst', 'hält', 'hold'), 'lassen': ('lässt', 'lässt', 'let'), 'essen': ('isst', 'isst', 'eat'),
    'geben': ('gibst', 'gibt', 'give'), 'helfen': ('hilfst', 'hilft', 'help'), 'nehmen': ('nimmst', 'nimmt', 'take'),
    'sprechen': ('sprichst', 'spricht', 'speak'), 'treffen': ('triffst', 'trifft', 'meet'), 'werfen': ('wirfst', 'wirft', 'throw'),
    'vergessen': ('vergisst', 'vergisst', 'forget'), 'sehen': ('siehst', 'sieht', 'see'), 'lesen': ('liest', 'liest', 'read'),
    'empfehlen': ('empfiehlst', 'empfiehlt', 'recommend'), 'stehlen': ('stiehlst', 'stiehlt', 'steal'),
}
FULL = {  # ich, du, er, wir, ihr
    'sein': ('bin', 'bist', 'ist', 'sind', 'seid', 'be'), 'haben': ('habe', 'hast', 'hat', 'haben', 'habt', 'have'),
    'werden': ('werde', 'wirst', 'wird', 'werden', 'werdet', 'become'), 'können': ('kann', 'kannst', 'kann', 'können', 'könnt', 'can'),
    'müssen': ('muss', 'musst', 'muss', 'müssen', 'müsst', 'must'), 'wollen': ('will', 'willst', 'will', 'wollen', 'wollt', 'want'),
    'dürfen': ('darf', 'darfst', 'darf', 'dürfen', 'dürft', 'may'), 'sollen': ('soll', 'sollst', 'soll', 'sollen', 'sollt', 'should'),
    'mögen': ('mag', 'magst', 'mag', 'mögen', 'mögt', 'like'), 'wissen': ('weiß', 'weißt', 'weiß', 'wissen', 'wisst', 'know'),
}
PERSONS = ['ich', 'du', 'er', 'wir', 'ihr']


def regular_forms(inf):
    stem = inf[:-2]
    e_insert = stem.endswith(('t', 'd')) or stem.endswith(('chn', 'ffn', 'gn'))
    s_end = stem.endswith(('s', 'ß', 'z', 'x'))
    du = stem + ('est' if e_insert else 't' if s_end else 'st')
    er = stem + ('et' if e_insert else 't')
    return (stem + 'e', du, er, inf, er)


def strong_forms(inf):
    du, er, _ = STRONG[inf]
    stem = inf[:-2]
    ihr = stem + ('et' if stem.endswith(('t', 'd')) else 't')
    return (stem + 'e', du, er, inf, ihr)


def conjugation(r):
    out = []
    table = {inf: regular_forms(inf) for inf, _ in REGULAR}
    table |= {inf: strong_forms(inf) for inf in STRONG}
    table |= {inf: v[:5] for inf, v in FULL.items()}
    for inf, forms in table.items():
        lvl = 1 if inf in REGULAR and inf in dict(REGULAR) else 2
        lvl = 2 if inf in STRONG else 3 if inf in FULL else 1
        all_forms = sorted(set(forms) | {inf[:-2] + 'en', inf[:-2] + 't', inf[:-2] + 'st'})
        for p, f in zip(PERSONS, forms):
            w = [x for x in all_forms if x != f]
            r.shuffle(w)
            out.append(item(S, lvl, 'Verbs', f'Fill in: {p} ___ ({inf})', f, w,
                            f'{p} {f}.', 'grammar:conjugation'))
    verbs = [(i, e) for i, e in REGULAR] + [(i, v[2]) for i, v in STRONG.items()] + [(i, v[5]) for i, v in FULL.items()]
    en = [e for _, e in verbs]
    de = [i for i, _ in verbs]
    for inf, e in verbs:
        out.append(item(S, 1, 'Vocabulary', f'What does “{inf}” mean?', f'to {e}', [f'to {x}' for x in r.sample(en, 8) if x != e],
                        f'{inf} = to {e}.', 'vocabulary:verbs'))
        out.append(item(S, 1, 'Vocabulary', f'What is “to {e}” in German?', inf, [x for x in r.sample(de, 8) if x != inf],
                        f'to {e} = {inf}.', 'vocabulary:verbs'))
    return out


# infinitive, participle, auxiliary
PERFEKT = [
    ('machen', 'gemacht', 'haben'), ('spielen', 'gespielt', 'haben'), ('lernen', 'gelernt', 'haben'), ('kaufen', 'gekauft', 'haben'),
    ('arbeiten', 'gearbeitet', 'haben'), ('warten', 'gewartet', 'haben'), ('besuchen', 'besucht', 'haben'),
    ('bezahlen', 'bezahlt', 'haben'), ('studieren', 'studiert', 'haben'), ('telefonieren', 'telefoniert', 'haben'),
    ('erklären', 'erklärt', 'haben'), ('kochen', 'gekocht', 'haben'), ('hören', 'gehört', 'haben'), ('sagen', 'gesagt', 'haben'),
    ('gehen', 'gegangen', 'sein'), ('fahren', 'gefahren', 'sein'), ('kommen', 'gekommen', 'sein'), ('bleiben', 'geblieben', 'sein'),
    ('fliegen', 'geflogen', 'sein'), ('laufen', 'gelaufen', 'sein'), ('reisen', 'gereist', 'sein'), ('sterben', 'gestorben', 'sein'),
    ('werden', 'geworden', 'sein'), ('sein', 'gewesen', 'sein'), ('aufstehen', 'aufgestanden', 'sein'),
    ('einschlafen', 'eingeschlafen', 'sein'), ('essen', 'gegessen', 'haben'), ('trinken', 'getrunken', 'haben'),
    ('sehen', 'gesehen', 'haben'), ('lesen', 'gelesen', 'haben'), ('schreiben', 'geschrieben', 'haben'),
    ('sprechen', 'gesprochen', 'haben'), ('nehmen', 'genommen', 'haben'), ('geben', 'gegeben', 'haben'),
    ('schlafen', 'geschlafen', 'haben'), ('finden', 'gefunden', 'haben'), ('helfen', 'geholfen', 'haben'),
    ('treffen', 'getroffen', 'haben'), ('wissen', 'gewusst', 'haben'), ('denken', 'gedacht', 'haben'),
    ('bringen', 'gebracht', 'haben'), ('kennen', 'gekannt', 'haben'), ('verstehen', 'verstanden', 'haben'),
    ('vergessen', 'vergessen', 'haben'), ('beginnen', 'begonnen', 'haben'), ('anrufen', 'angerufen', 'haben'),
    ('einkaufen', 'eingekauft', 'haben'), ('singen', 'gesungen', 'haben'), ('tragen', 'getragen', 'haben'),
    ('waschen', 'gewaschen', 'haben'), ('verlieren', 'verloren', 'haben'), ('gewinnen', 'gewonnen', 'haben'),
    ('bekommen', 'bekommen', 'haben'), ('fernsehen', 'ferngesehen', 'haben'),
]
AUX = {'haben': {'ich': 'habe', 'du': 'hast', 'er': 'hat', 'wir': 'haben', 'ihr': 'habt'},
       'sein': {'ich': 'bin', 'du': 'bist', 'er': 'ist', 'wir': 'sind', 'ihr': 'seid'}}


def perfekt(r):
    out = []
    parts = [p for _, p, _ in PERFEKT]
    for inf, part, aux in PERFEKT:
        stem = inf[:-2] if inf.endswith('en') else inf[:-1]
        w = ['ge' + stem + 't', 'ge' + inf, inf, 'ge' + stem + 'en'] + [x for x in r.sample(parts, 3) if x != part]
        p = r.choice(PERSONS)
        out.append(item(S, 2, 'Perfekt', f'Perfekt: {p} {AUX[aux][p]} ___ ({inf})', part, [x for x in w if x != part],
                        f'{inf} → {part} (with {aux}).', 'grammar:perfekt'))
        p2 = r.choice(PERSONS)
        right = AUX[aux][p2]
        other = AUX['sein' if aux == 'haben' else 'haben'][p2]
        w2 = [other, AUX[aux]['wir' if p2 != 'wir' else 'er'], AUX['sein' if aux == 'haben' else 'haben']['er' if p2 != 'er' else 'wir']]
        out.append(item(S, 3, 'Perfekt', f'Choose the helper verb: {p2} ___ {part}.', right, w2,
                        f'{inf} takes “{aux}” in the Perfekt.', 'grammar:perfekt'))
    return out


ACC_DEF = {'der': 'den', 'die': 'die', 'das': 'das'}
ACC_IND = {'der': 'einen', 'die': 'eine', 'das': 'ein'}
DAT_DEF = {'der': 'dem', 'die': 'der', 'das': 'dem'}
KEIN = {'der': 'keinen', 'die': 'keine', 'das': 'kein'}
# Weak masculine nouns add -n/-en outside the nominative (den Namen), and
# das Herz is irregular (dem Herzen): left out of the case drills.
WEAK = {'Name', 'Nachbar', 'Löwe', 'Affe', 'Elefant', 'Bär', 'Bauer', 'Polizist', 'Herz'}
CASE_NOUNS = [x for x in NOUNS if x[1] not in WEAK and x[2] not in ('vegetables', 'fruit', 'weather', 'trousers', 'glasses', 'stairs')
              and not x[1].endswith(('tag', 'ar', 'ember', 'ober', 'ril', 'ai', 'uni', 'uli', 'ust', 'ärz', 'ling', 'mer', 'bst', 'nter'))]


def cases(r):
    out = []
    picks = r.sample(CASE_NOUNS, min(len(CASE_NOUNS), 150))
    for a, n, e in picks:
        right = ACC_DEF[a]
        verb = r.choice(['Ich sehe', 'Wir suchen', 'Sie kauft', 'Er braucht', 'Ich finde'])
        out.append(item(S, 2, 'Cases', f'Accusative: {verb} ___ {n}.', right, ['der', 'dem', 'des', 'die', 'das'],
                        f'{a} → {right} in the accusative.', 'grammar:cases'))
    for a, n, e in r.sample(CASE_NOUNS, min(len(CASE_NOUNS), 110)):
        right = ACC_IND[a]
        out.append(item(S, 2, 'Cases', f'Accusative: Ich habe ___ {n}.', right, ['ein', 'einen', 'eine', 'einem', 'einer'],
                        f'{a} {n} → {right} {n}.', 'grammar:cases'))
    people = [x for x in CASE_NOUNS if x[2] in ('father', 'mother', 'brother', 'sister', 'son', 'daughter', 'uncle', 'aunt',
                                                 'child', 'neighbour', 'teacher', 'doctor', 'waiter', 'dog', 'cat', 'family')]
    things = [x for x in CASE_NOUNS if x[2] in ('car', 'bus', 'train', 'bicycle', 'taxi', 'tram', 'aeroplane', 'ship', 'boat',
                                                 'motorbike', 'pen', 'pencil', 'key', 'ball', 'computer')]
    for a, n, e in people + things:
        right = DAT_DEF[a]
        frame = 'Ich spreche mit' if (a, n, e) in people else 'Ich fahre mit' if e in ('car', 'bus', 'train', 'bicycle', 'taxi', 'tram', 'aeroplane', 'ship', 'boat', 'motorbike') else 'Ich schreibe mit'
        out.append(item(S, 3, 'Cases', f'Dative: {frame} ___ {n}.', right, ['den', 'die', 'das', 'des', 'dem', 'der'],
                        f'mit takes the dative: {a} → {right}.', 'grammar:cases'))
    for a, n, e in r.sample(CASE_NOUNS, min(len(CASE_NOUNS), 120)):
        right = KEIN[a]
        out.append(item(S, 2, 'Cases', f'Negate it: Ich habe ___ {n}.', right, ['kein', 'keine', 'keinen', 'keinem', 'nicht'],
                        f'{a} {n} → {right} {n} (accusative).', 'grammar:negation'))
    return out


def plurals(r):
    raw = json.loads((ROOT / 'android' / 'app' / 'src' / 'main' / 'assets' / 'german_plurals.json').read_text(encoding='utf-8'))
    arts = json.loads((ROOT / 'android' / 'app' / 'src' / 'main' / 'assets' / 'german_articles.json').read_text(encoding='utf-8'))
    out = []
    for sing, pl in raw.items():
        if not pl:
            continue  # no plural (uncountable)
        if pl == sing:
            w = [sing + 'e', sing + 'en', sing + 's', sing + 'er']
        else:
            w = [sing + 'e', sing + 'en', sing + 'n', sing + 's', sing + 'er', pl + 'n' if not pl.endswith('n') else pl[:-1]]
        w = [x for x in w if x != pl]
        art = arts.get(sing)
        shown = f'{art} {sing}' if art else sing
        out.append(item(S, 3, 'Plurals', f'What is the plural of “{shown}”?', f'die {pl}', [f'die {x}' for x in w],
                        f'{shown} → die {pl}.', 'grammar:plurals'))
    return out


def generate():
    r = rng(81)
    return dedupe(numbers(r) + vocab(r) + conjugation(r) + perfekt(r) + cases(r) + plurals(r))


if __name__ == '__main__':
    from common import write
    print('de', write('de', generate()))
