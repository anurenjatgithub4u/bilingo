"""Kerala PSC practice in English and Malayalam: Kerala, the Kerala
renaissance, India, science and simple maths. Facts come from tables of
fixed, well-established facts (no counts or office-holders that change);
maths is worked out by code.

Each item has the usual English fields plus prompt_ml, options_ml (same order
as options) and explanation_ml. The Malayalam was written with AI help and
needs a native speaker's check before it is relied on.
"""
import math

from common import dedupe, num, rng

S = 'psc'
LABEL = {
    'kerala': ('Kerala', 'കേരളം'),
    'renaissance': ('Renaissance', 'നവോത്ഥാനം'),
    'india': ('India', 'ഇന്ത്യ'),
    'science': ('Science', 'ശാസ്ത്രം'),
    'maths': ('Maths', 'ഗണിതം'),
}


def pair(x):
    return x if isinstance(x, tuple) else (str(x), str(x))


def q(level, section, sub, prompt, right, wrongs, why):
    """One bilingual question; prompt, options and why are (en, ml) pairs or
    plain values that read the same in both."""
    right = pair(right)
    opts = [right]
    seen = {right[0], right[1]}
    for w in wrongs:
        w = pair(w)
        if w[0] in seen or w[1] in seen or not w[0].strip():
            continue
        seen.update(w)
        opts.append(w)
        if len(opts) == 4:
            break
    if len(opts) < 4:
        return None
    prompt, why = pair(prompt), pair(why)
    return {
        'subject': S,
        'difficulty': level,
        'kind': LABEL[section][0],
        'kind_ml': LABEL[section][1],
        'prompt': prompt[0],
        'prompt_ml': prompt[1],
        'options': [o[0] for o in opts],
        'options_ml': [o[1] for o in opts],
        'answer': 0,
        'explanation': why[0],
        'explanation_ml': why[1],
        'topic': f'{section}:{sub}',
    }


def table(r, rows, level, section, sub, ask, why, reverse=None):
    """rows: ((k_en, k_ml), (v_en, v_ml)). ask/why/reverse: (en, ml) templates
    with {k} and {v}. Wrong answers come from other rows."""
    out = []
    values = sorted({v for _, v in rows})
    for k, v in rows:
        wrong = [x for x in values if x != v]
        r.shuffle(wrong)
        out.append(q(level, section, sub, fill(ask, k, v), v, wrong, fill(why, k, v)))
    if reverse:
        keys = [k for k, _ in rows]
        for k, v in rows:
            if sum(1 for _, x in rows if x == v) != 1:
                continue  # several answers fit
            wrong = [x for x in keys if x != k]
            r.shuffle(wrong)
            out.append(q(level, section, sub, fill(reverse, k, v), k, wrong, fill(why, k, v)))
    return out


def fill(t, k, v):
    k, v = pair(k), pair(v)
    return (t[0].format(k=k[0], v=v[0]), t[1].format(k=k[1], v=v[1]))


def facts(r, rows, section, sub, level=2):
    """rows: (question (en, ml), answer, [wrong answers], why (en, ml) or None)."""
    out = []
    for prompt, right, wrongs, why in rows:
        right = pair(right)
        why = why or (f'Answer: {right[0]}.', f'ഉത്തരം: {right[1]}.')
        out.append(q(level, section, sub, prompt, right, wrongs, why))
    return out


# ----------------------------------------------------------------- Kerala
D = {
    'tvm': ('Thiruvananthapuram', 'തിരുവനന്തപുരം'), 'klm': ('Kollam', 'കൊല്ലം'), 'pta': ('Pathanamthitta', 'പത്തനംതിട്ട'),
    'alp': ('Alappuzha', 'ആലപ്പുഴ'), 'ktm': ('Kottayam', 'കോട്ടയം'), 'idk': ('Idukki', 'ഇടുക്കി'), 'ekm': ('Ernakulam', 'എറണാകുളം'),
    'tsr': ('Thrissur', 'തൃശ്ശൂർ'), 'pkd': ('Palakkad', 'പാലക്കാട്'), 'mlp': ('Malappuram', 'മലപ്പുറം'), 'kkd': ('Kozhikode', 'കോഴിക്കോട്'),
    'wyd': ('Wayanad', 'വയനാട്'), 'knr': ('Kannur', 'കണ്ണൂർ'), 'ksd': ('Kasaragod', 'കാസർഗോഡ്'),
}
DISTRICTS = list(D.values())

PLACES = [
    (('Silent Valley National Park', 'സൈലന്റ് വാലി ദേശീയോദ്യാനം'), 'pkd'), (('Eravikulam National Park', 'ഇരവികുളം ദേശീയോദ്യാനം'), 'idk'),
    (('Anamudi peak', 'ആനമുടി'), 'idk'), (('Thekkady', 'തേക്കടി'), 'idk'), (('Munnar', 'മൂന്നാർ'), 'idk'),
    (('Sasthamkotta Lake', 'ശാസ്താംകോട്ട തടാകം'), 'klm'), (('Bekal Fort', 'ബേക്കൽ കോട്ട'), 'ksd'), (('Edakkal Caves', 'എടക്കൽ ഗുഹകൾ'), 'wyd'),
    (('Banasura Sagar Dam', 'ബാണാസുരസാഗർ അണക്കെട്ട്'), 'wyd'), (('Muzhappilangad Drive-in Beach', 'മുഴപ്പിലങ്ങാട് ഡ്രൈവ്-ഇൻ ബീച്ച്'), 'knr'),
    (('Kovalam Beach', 'കോവളം ബീച്ച്'), 'tvm'), (('Athirappilly Falls', 'അതിരപ്പിള്ളി വെള്ളച്ചാട്ടം'), 'tsr'),
    (('Guruvayur Temple', 'ഗുരുവായൂർ ക്ഷേത്രം'), 'tsr'), (('Sabarimala', 'ശബരിമല'), 'pta'),
    (('Sree Padmanabhaswamy Temple', 'ശ്രീ പത്മനാഭസ്വാമി ക്ഷേത്രം'), 'tvm'), (('Thumba rocket launching station', 'തുമ്പ റോക്കറ്റ് വിക്ഷേപണ കേന്ദ്രം'), 'tvm'),
    (('Kerala Kalamandalam', 'കേരള കലാമണ്ഡലം'), 'tsr'), (('Malampuzha Dam', 'മലമ്പുഴ അണക്കെട്ട്'), 'pkd'),
    (('Idukki Arch Dam', 'ഇടുക്കി ആർച്ച് ഡാം'), 'idk'), (('Aranmula', 'ആറന്മുള'), 'pta'), (('Kappad Beach', 'കാപ്പാട് ബീച്ച്'), 'kkd'),
    (('Mattancherry Palace', 'മട്ടാഞ്ചേരി കൊട്ടാരം'), 'ekm'), (('Kottakkal Arya Vaidya Sala', 'കോട്ടക്കൽ ആര്യവൈദ്യശാല'), 'mlp'),
    (('Kuttanad', 'കുട്ടനാട്'), 'alp'), (('Punnamada Lake', 'പുന്നമട കായൽ'), 'alp'), (('Kumarakom Bird Sanctuary', 'കുമരകം പക്ഷിസങ്കേതം'), 'ktm'),
    (('Thangassery', 'തങ്കശ്ശേരി'), 'klm'), (('Ponmudi', 'പൊന്മുടി'), 'tvm'), (('Neyyar Dam', 'നെയ്യാർ അണക്കെട്ട്'), 'tvm'),
    (('Parambikulam Tiger Reserve', 'പറമ്പിക്കുളം കടുവാ സങ്കേതം'), 'pkd'), (('Attappadi', 'അട്ടപ്പാടി'), 'pkd'),
    (('Thusharagiri Falls', 'തുഷാരഗിരി വെള്ളച്ചാട്ടം'), 'kkd'), (('Beypore', 'ബേപ്പൂർ'), 'kkd'), (('Nilambur', 'നിലമ്പൂർ'), 'mlp'),
    (('Thenmala', 'തെന്മല'), 'klm'), (('Jatayu Earth’s Center', 'ജടായുപ്പാറ'), 'klm'), (('Aralam Wildlife Sanctuary', 'ആറളം വന്യജീവി സങ്കേതം'), 'knr'),
    (('Parassinikkadavu', 'പറശ്ശിനിക്കടവ്'), 'knr'), (('Ananthapura Lake Temple', 'അനന്തപുര തടാക ക്ഷേത്രം'), 'ksd'), (('Ranipuram', 'റാണിപുരം'), 'ksd'),
    (('The Chinese fishing nets of Fort Kochi', 'ഫോർട്ട് കൊച്ചിയിലെ ചീനവലകൾ'), 'ekm'), (('Hill Palace, Tripunithura', 'തൃപ്പൂണിത്തുറ ഹിൽ പാലസ്'), 'ekm'),
    (('Vadakkunnathan Temple', 'വടക്കുന്നാഥ ക്ഷേത്രം'), 'tsr'), (('Peechi Dam', 'പീച്ചി അണക്കെട്ട്'), 'tsr'), (('Thirunelli Temple', 'തിരുനെല്ലി ക്ഷേത്രം'), 'wyd'),
    (('Pookode Lake', 'പൂക്കോട് തടാകം'), 'wyd'), (('Gavi', 'ഗവി'), 'pta'), (('Konni elephant camp', 'കോന്നി ആനക്കൂട്'), 'pta'),
    (('Ettumanoor Mahadeva Temple', 'ഏറ്റുമാനൂർ മഹാദേവ ക്ഷേത്രം'), 'ktm'), (('Ambalappuzha Sri Krishna Temple', 'അമ്പലപ്പുഴ ശ്രീകൃഷ്ണ ക്ഷേത്രം'), 'alp'),
    (('Krishnapuram Palace', 'കൃഷ്ണപുരം കൊട്ടാരം'), 'alp'), (('Thirunavaya', 'തിരുനാവായ'), 'mlp'), (('Vizhinjam port', 'വിഴിഞ്ഞം തുറമുഖം'), 'tvm'),
]


def dist(*codes):
    return [D[c] for c in codes]


def district_fact(en, ml, code, why=None):
    wrong = [x for c, x in D.items() if c != code]
    return ((en, ml), D[code], wrong, why)


KERALA = [
    district_fact('Which is the largest district of Kerala by area?', 'വിസ്തീർണ്ണത്തിൽ കേരളത്തിലെ ഏറ്റവും വലിയ ജില്ല ഏത്?', 'pkd'),
    district_fact('Which is the smallest district of Kerala by area?', 'വിസ്തീർണ്ണത്തിൽ കേരളത്തിലെ ഏറ്റവും ചെറിയ ജില്ല ഏത്?', 'alp'),
    district_fact('Which district of Kerala had the most people in the 2011 census?', '2011 സെൻസസ് പ്രകാരം ഏറ്റവും കൂടുതൽ ജനസംഖ്യയുള്ള ജില്ല ഏത്?', 'mlp'),
    district_fact('Which district of Kerala had the fewest people in the 2011 census?', '2011 സെൻസസ് പ്രകാരം ഏറ്റവും കുറവ് ജനസംഖ്യയുള്ള ജില്ല ഏത്?', 'wyd'),
    district_fact('Which is the youngest (most recently formed) district of Kerala?', 'കേരളത്തിൽ ഏറ്റവും ഒടുവിൽ രൂപീകരിച്ച ജില്ല ഏത്?', 'ksd',
                  ('Kasaragod was formed in 1984.', 'കാസർഗോഡ് 1984-ൽ രൂപീകരിച്ചു.')),
    district_fact('Which is the northernmost district of Kerala?', 'കേരളത്തിന്റെ ഏറ്റവും വടക്കേയറ്റത്തെ ജില്ല ഏത്?', 'ksd'),
    district_fact('Which is the southernmost district of Kerala?', 'കേരളത്തിന്റെ ഏറ്റവും തെക്കേയറ്റത്തെ ജില്ല ഏത്?', 'tvm'),
    district_fact('Which district is called the “Venice of the East”?', '“കിഴക്കിന്റെ വെനീസ്” എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'alp'),
    district_fact('Which district is known as the cultural capital of Kerala?', 'കേരളത്തിന്റെ സാംസ്കാരിക തലസ്ഥാനം എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'tsr'),
    district_fact('Which district is called the land of letters, latex and lakes?', 'അക്ഷരങ്ങളുടെയും റബ്ബറിന്റെയും തടാകങ്ങളുടെയും നാട് എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'ktm'),
    district_fact('Which district is called the land of looms and lores?', 'തറികളുടെയും തിറകളുടെയും നാട് എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'knr'),
    district_fact('Which district is called the spice garden of Kerala?', 'കേരളത്തിന്റെ സുഗന്ധവ്യഞ്ജനത്തോട്ടം എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'idk'),
    district_fact('Which district is called the granary of Kerala?', 'കേരളത്തിന്റെ നെല്ലറ എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'pkd'),
    district_fact('Which district is called the land of seven languages?', 'സപ്തഭാഷാ സംഗമഭൂമി എന്നറിയപ്പെടുന്ന ജില്ല ഏത്?', 'ksd'),
    (('Kerala state was formed on which date?', 'കേരള സംസ്ഥാനം രൂപീകരിച്ചത് എന്ന്?'), ('1 November 1956', '1956 നവംബർ 1'),
     [('15 August 1947', '1947 ഓഗസ്റ്റ് 15'), ('26 January 1950', '1950 ജനുവരി 26'), ('1 November 1957', '1957 നവംബർ 1')],
     ('Kerala was formed on 1 November 1956, now celebrated as Kerala Piravi.', '1956 നവംബർ 1-ന് കേരളം രൂപീകരിച്ചു; ഈ ദിനം കേരളപ്പിറവിയായി ആഘോഷിക്കുന്നു.')),
    (('How many districts does Kerala have?', 'കേരളത്തിൽ എത്ര ജില്ലകളുണ്ട്?'), 14, [12, 13, 15], None),
    (('How many rivers does Kerala have?', 'കേരളത്തിൽ എത്ര നദികളുണ്ട്?'), 44, [41, 40, 46], None),
    (('How many of Kerala’s rivers flow east?', 'കേരളത്തിലെ എത്ര നദികൾ കിഴക്കോട്ട് ഒഴുകുന്നു?'), 3, [2, 4, 5],
     ('Kabani, Bhavani and Pambar flow east.', 'കബനി, ഭവാനി, പാമ്പാർ എന്നിവ കിഴക്കോട്ട് ഒഴുകുന്നു.')),
    (('Which of these rivers of Kerala flows east?', 'ഇവയിൽ കിഴക്കോട്ട് ഒഴുകുന്ന കേരളത്തിലെ നദി ഏത്?'), ('Kabani', 'കബനി'),
     [('Periyar', 'പെരിയാർ'), ('Chaliyar', 'ചാലിയാർ'), ('Pamba', 'പമ്പ')], None),
    (('What is the highest peak in Kerala?', 'കേരളത്തിലെ ഏറ്റവും ഉയരം കൂടിയ കൊടുമുടി ഏത്?'), ('Anamudi', 'ആനമുടി'),
     [('Meesapulimala', 'മീശപ്പുലിമല'), ('Agasthyarkoodam', 'അഗസ്ത്യാർകൂടം'), ('Chembra Peak', 'ചെമ്പ്ര മല')], None),
    (('Which is the longest river in Kerala?', 'കേരളത്തിലെ ഏറ്റവും നീളം കൂടിയ നദി ഏത്?'), ('Periyar', 'പെരിയാർ'),
     [('Bharathapuzha', 'ഭാരതപ്പുഴ'), ('Pamba', 'പമ്പ'), ('Chaliyar', 'ചാലിയാർ')], None),
    (('Which is the second longest river in Kerala?', 'കേരളത്തിലെ നീളത്തിൽ രണ്ടാമത്തെ നദി ഏത്?'), ('Bharathapuzha', 'ഭാരതപ്പുഴ'),
     [('Periyar', 'പെരിയാർ'), ('Pamba', 'പമ്പ'), ('Chaliyar', 'ചാലിയാർ')], None),
    (('Which river is also called Nila?', '“നിള” എന്നും അറിയപ്പെടുന്ന നദി ഏത്?'), ('Bharathapuzha', 'ഭാരതപ്പുഴ'),
     [('Periyar', 'പെരിയാർ'), ('Pamba', 'പമ്പ'), ('Kabani', 'കബനി')], None),
    (('Which river is called the lifeline of Kerala?', 'കേരളത്തിന്റെ ജീവനാഡി എന്നറിയപ്പെടുന്ന നദി ഏത്?'), ('Periyar', 'പെരിയാർ'),
     [('Bharathapuzha', 'ഭാരതപ്പുഴ'), ('Chaliyar', 'ചാലിയാർ'), ('Kabani', 'കബനി')], None),
    (('On the banks of which river is the Maramon Convention held?', 'മാരാമൺ കൺവെൻഷൻ നടക്കുന്നത് ഏത് നദിയുടെ തീരത്താണ്?'), ('Pamba', 'പമ്പ'),
     [('Periyar', 'പെരിയാർ'), ('Bharathapuzha', 'ഭാരതപ്പുഴ'), ('Chaliyar', 'ചാലിയാർ')], None),
    (('Which is the largest lake in Kerala?', 'കേരളത്തിലെ ഏറ്റവും വലിയ കായൽ ഏത്?'), ('Vembanad Lake', 'വേമ്പനാട്ട് കായൽ'),
     [('Ashtamudi Lake', 'അഷ്ടമുടി കായൽ'), ('Sasthamkotta Lake', 'ശാസ്താംകോട്ട തടാകം'), ('Kayamkulam Lake', 'കായംകുളം കായൽ')], None),
    (('Which is the largest freshwater lake in Kerala?', 'കേരളത്തിലെ ഏറ്റവും വലിയ ശുദ്ധജല തടാകം ഏത്?'), ('Sasthamkotta Lake', 'ശാസ്താംകോട്ട തടാകം'),
     [('Vembanad Lake', 'വേമ്പനാട്ട് കായൽ'), ('Pookode Lake', 'പൂക്കോട് തടാകം'), ('Ashtamudi Lake', 'അഷ്ടമുടി കായൽ')], None),
    (('Which region is called the rice bowl of Kerala?', 'കേരളത്തിന്റെ നെല്ലറ എന്നറിയപ്പെടുന്ന പ്രദേശം ഏത്?'), ('Kuttanad', 'കുട്ടനാട്'),
     [('Attappadi', 'അട്ടപ്പാടി'), ('Munnar', 'മൂന്നാർ'), ('Kumarakom', 'കുമരകം')], None),
    (('What is the state bird of Kerala?', 'കേരളത്തിന്റെ സംസ്ഥാന പക്ഷി ഏത്?'), ('Great hornbill', 'മലമുഴക്കി വേഴാമ്പൽ'),
     [('Peacock', 'മയിൽ'), ('Kingfisher', 'മീൻകൊത്തി'), ('Parrot', 'തത്ത')], None),
    (('What is the state animal of Kerala?', 'കേരളത്തിന്റെ സംസ്ഥാന മൃഗം ഏത്?'), ('Indian elephant', 'ആന'),
     [('Tiger', 'കടുവ'), ('Nilgiri tahr', 'വരയാട്'), ('Lion-tailed macaque', 'സിംഹവാലൻ കുരങ്ങ്')], None),
    (('What is the state flower of Kerala?', 'കേരളത്തിന്റെ സംസ്ഥാന പുഷ്പം ഏത്?'), ('Kanikonna (golden shower)', 'കണിക്കൊന്ന'),
     [('Lotus', 'താമര'), ('Jasmine', 'മുല്ല'), ('Hibiscus', 'ചെമ്പരത്തി')], None),
    (('What is the state tree of Kerala?', 'കേരളത്തിന്റെ സംസ്ഥാന വൃക്ഷം ഏത്?'), ('Coconut palm', 'തെങ്ങ്'),
     [('Teak', 'തേക്ക്'), ('Jackfruit tree', 'പ്ലാവ്'), ('Mango tree', 'മാവ്')], None),
    (('What is the state fish of Kerala?', 'കേരളത്തിന്റെ സംസ്ഥാന മത്സ്യം ഏത്?'), ('Pearl spot (karimeen)', 'കരിമീൻ'),
     [('Sardine', 'മത്തി'), ('Mackerel', 'അയല'), ('Tilapia', 'തിലാപ്പിയ')], None),
    (('What is the state fruit of Kerala?', 'കേരളത്തിന്റെ സംസ്ഥാന ഫലം ഏത്?'), ('Jackfruit', 'ചക്ക'),
     [('Mango', 'മാങ്ങ'), ('Banana', 'വാഴപ്പഴം'), ('Pineapple', 'കൈതച്ചക്ക')], None),
    (('Which was Kerala’s first national park?', 'കേരളത്തിലെ ആദ്യത്തെ ദേശീയോദ്യാനം ഏത്?'), ('Eravikulam', 'ഇരവികുളം'),
     [('Silent Valley', 'സൈലന്റ് വാലി'), ('Periyar', 'പെരിയാർ'), ('Mathikettan Shola', 'മതികെട്ടാൻ ചോല')], None),
    (('Which national park in Kerala is known for the Nilgiri tahr?', 'വരയാടുകൾക്ക് പ്രസിദ്ധമായ കേരളത്തിലെ ദേശീയോദ്യാനം ഏത്?'), ('Eravikulam', 'ഇരവികുളം'),
     [('Silent Valley', 'സൈലന്റ് വാലി'), ('Periyar', 'പെരിയാർ'), ('Pampadum Shola', 'പാമ്പാടുംചോല')], None),
    (('Where did Vasco da Gama land in 1498?', '1498-ൽ വാസ്കോ ഡ ഗാമ കപ്പലിറങ്ങിയത് എവിടെ?'), ('Kappad', 'കാപ്പാട്'),
     [('Fort Kochi', 'ഫോർട്ട് കൊച്ചി'), ('Thangassery', 'തങ്കശ്ശേരി'), ('Beypore', 'ബേപ്പൂർ')], None),
    (('In which year did Vasco da Gama reach Kerala?', 'വാസ്കോ ഡ ഗാമ കേരളത്തിലെത്തിയ വർഷം?'), 1498, [1492, 1510, 1503], None),
    (('Which city is called the Queen of the Arabian Sea?', '“അറബിക്കടലിന്റെ റാണി” എന്നറിയപ്പെടുന്ന നഗരം ഏത്?'), ('Kochi', 'കൊച്ചി'),
     [('Kozhikode', 'കോഴിക്കോട്'), ('Kollam', 'കൊല്ലം'), ('Alappuzha', 'ആലപ്പുഴ')], None),
    (('Which was the first town in India to achieve full literacy (1989)?', 'ഇന്ത്യയിൽ ആദ്യമായി സമ്പൂർണ്ണ സാക്ഷരത നേടിയ പട്ടണം (1989) ഏത്?'), ('Kottayam', 'കോട്ടയം'),
     [('Kochi', 'കൊച്ചി'), ('Thrissur', 'തൃശ്ശൂർ'), ('Kozhikode', 'കോഴിക്കോട്')], None),
    (('Which was the first district in India to achieve full literacy (1990)?', 'ഇന്ത്യയിൽ ആദ്യമായി സമ്പൂർണ്ണ സാക്ഷരത നേടിയ ജില്ല (1990) ഏത്?'), D['ekm'],
     dist('ktm', 'tsr', 'kkd'), None),
    (('Where is the High Court of Kerala?', 'കേരള ഹൈക്കോടതി എവിടെയാണ്?'), ('Kochi', 'കൊച്ചി'),
     [('Thiruvananthapuram', 'തിരുവനന്തപുരം'), ('Kozhikode', 'കോഴിക്കോട്'), ('Thrissur', 'തൃശ്ശൂർ')], None),
    (('How many elected members does the Kerala Legislative Assembly have?', 'കേരള നിയമസഭയിൽ തിരഞ്ഞെടുക്കപ്പെടുന്ന എത്ര അംഗങ്ങളുണ്ട്?'), 140, [120, 150, 160], None),
    (('How many Lok Sabha seats does Kerala have?', 'കേരളത്തിന് എത്ര ലോക്സഭാ സീറ്റുകളുണ്ട്?'), 20, [18, 22, 25], None),
    (('How many Rajya Sabha seats does Kerala have?', 'കേരളത്തിന് എത്ര രാജ്യസഭാ സീറ്റുകളുണ്ട്?'), 9, [7, 10, 12], None),
    (('In which year did Malayalam get classical language status?', 'മലയാളത്തിന് ശ്രേഷ്ഠഭാഷാ പദവി ലഭിച്ച വർഷം?'), 2013, [2004, 2008, 2015], None),
    (('Which is the classical dance form of Kerala?', 'കേരളത്തിന്റെ ശാസ്ത്രീയ നൃത്തരൂപം ഏത്?'), ('Mohiniyattam', 'മോഹിനിയാട്ടം'),
     [('Bharatanatyam', 'ഭരതനാട്യം'), ('Kuchipudi', 'കുച്ചിപ്പുടി'), ('Odissi', 'ഒഡീസി')], None),
    (('In which year was the first rocket launched from Thumba?', 'തുമ്പയിൽ നിന്ന് ആദ്യ റോക്കറ്റ് വിക്ഷേപിച്ച വർഷം?'), 1963, [1969, 1975, 1960], None),
    (('Which was Kerala’s first hydro-electric project?', 'കേരളത്തിലെ ആദ്യത്തെ ജലവൈദ്യുത പദ്ധതി ഏത്?'), ('Pallivasal', 'പള്ളിവാസൽ'),
     [('Idukki', 'ഇടുക്കി'), ('Sabarigiri', 'ശബരിഗിരി'), ('Kuttiyadi', 'കുറ്റ്യാടി')], None),
    (('Which is the largest hydro-electric project in Kerala?', 'കേരളത്തിലെ ഏറ്റവും വലിയ ജലവൈദ്യുത പദ്ധതി ഏത്?'), ('Idukki', 'ഇടുക്കി'),
     [('Pallivasal', 'പള്ളിവാസൽ'), ('Sabarigiri', 'ശബരിഗിരി'), ('Kuttiyadi', 'കുറ്റ്യാടി')], None),
    (('Who was the first Chief Minister of Kerala?', 'കേരളത്തിന്റെ ആദ്യ മുഖ്യമന്ത്രി ആര്?'), ('E. M. S. Namboodiripad', 'ഇ.എം.എസ്. നമ്പൂതിരിപ്പാട്'),
     [('Pattom A. Thanu Pillai', 'പട്ടം എ. താണുപിള്ള'), ('R. Sankar', 'ആർ. ശങ്കർ'), ('C. Achutha Menon', 'സി. അച്യുതമേനോൻ')], None),
    (('Who was the first Governor of Kerala?', 'കേരളത്തിന്റെ ആദ്യ ഗവർണർ ആര്?'), ('B. Ramakrishna Rao', 'ബി. രാമകൃഷ്ണ റാവു'),
     [('V. V. Giri', 'വി.വി. ഗിരി'), ('Ajit Prasad Jain', 'അജിത് പ്രസാദ് ജെയിൻ'), ('Jyothi Venkatachellum', 'ജ്യോതി വെങ്കിടാചലം')], None),
    (('Which was the first Malayalam newspaper?', 'ആദ്യത്തെ മലയാള പത്രം ഏത്?'), ('Rajyasamacharam', 'രാജ്യസമാചാരം'),
     [('Deepika', 'ദീപിക'), ('Malayala Manorama', 'മലയാള മനോരമ'), ('Mathrubhumi', 'മാതൃഭൂമി')],
     ('Rajyasamacharam was started by Hermann Gundert in 1847.', 'ഹെർമൻ ഗുണ്ടർട്ട് 1847-ൽ ആരംഭിച്ചതാണ് രാജ്യസമാചാരം.')),
    (('Which is considered the first Malayalam novel?', 'ആദ്യത്തെ മലയാള നോവലായി കണക്കാക്കുന്നത് ഏത്?'), ('Kundalatha', 'കുന്ദലത'),
     [('Marthandavarma', 'മാർത്താണ്ഡവർമ്മ'), ('Ramarajabahadur', 'രാമരാജാബഹദൂർ'), ('Chemmeen', 'ചെമ്മീൻ')],
     ('Kundalatha by Appu Nedungadi came out in 1887.', 'അപ്പു നെടുങ്ങാടിയുടെ കുന്ദലത 1887-ൽ പ്രസിദ്ധീകരിച്ചു.')),
    (('Who won the first Jnanpith Award?', 'ആദ്യത്തെ ജ്ഞാനപീഠ പുരസ്കാരം നേടിയതാര്?'), ('G. Sankara Kurup', 'ജി. ശങ്കരക്കുറുപ്പ്'),
     [('Thakazhi Sivasankara Pillai', 'തകഴി ശിവശങ്കരപ്പിള്ള'), ('S. K. Pottekkatt', 'എസ്.കെ. പൊറ്റെക്കാട്ട്'), ('M. T. Vasudevan Nair', 'എം.ടി. വാസുദേവൻ നായർ')],
     ('G. Sankara Kurup won it in 1965 for Odakkuzhal.', 'ഓടക്കുഴലിന് 1965-ൽ ജി. ശങ്കരക്കുറുപ്പിന് ലഭിച്ചു.')),
]


BOOKS = [
    (('Indulekha', 'ഇന്ദുലേഖ'), ('O. Chandu Menon', 'ഒ. ചന്തുമേനോൻ')),
    (('Marthandavarma', 'മാർത്താണ്ഡവർമ്മ'), ('C. V. Raman Pillai', 'സി.വി. രാമൻപിള്ള')),
    (('Chemmeen', 'ചെമ്മീൻ'), ('Thakazhi Sivasankara Pillai', 'തകഴി ശിവശങ്കരപ്പിള്ള')),
    (('Kayar', 'കയർ'), ('Thakazhi Sivasankara Pillai', 'തകഴി ശിവശങ്കരപ്പിള്ള')),
    (('Randamoozham', 'രണ്ടാമൂഴം'), ('M. T. Vasudevan Nair', 'എം.ടി. വാസുദേവൻ നായർ')),
    (('Naalukettu', 'നാലുകെട്ട്'), ('M. T. Vasudevan Nair', 'എം.ടി. വാസുദേവൻ നായർ')),
    (('Khasakkinte Itihasam', 'ഖസാക്കിന്റെ ഇതിഹാസം'), ('O. V. Vijayan', 'ഒ.വി. വിജയൻ')),
    (('Balyakalasakhi', 'ബാല്യകാലസഖി'), ('Vaikom Muhammad Basheer', 'വൈക്കം മുഹമ്മദ് ബഷീർ')),
    (('Pathummayude Aadu', 'പാത്തുമ്മയുടെ ആട്'), ('Vaikom Muhammad Basheer', 'വൈക്കം മുഹമ്മദ് ബഷീർ')),
    (('Oru Desathinte Katha', 'ഒരു ദേശത്തിന്റെ കഥ'), ('S. K. Pottekkatt', 'എസ്.കെ. പൊറ്റെക്കാട്ട്')),
    (('Odakkuzhal', 'ഓടക്കുഴൽ'), ('G. Sankara Kurup', 'ജി. ശങ്കരക്കുറുപ്പ്')),
    (('Veena Poovu', 'വീണപൂവ്'), ('Kumaran Asan', 'കുമാരനാശാൻ')),
    (('Duravastha', 'ദുരവസ്ഥ'), ('Kumaran Asan', 'കുമാരനാശാൻ')),
    (('Aithihyamala', 'ഐതിഹ്യമാല'), ('Kottarathil Sankunni', 'കൊട്ടാരത്തിൽ ശങ്കുണ്ണി')),
    (('Mayyazhippuzhayude Theerangalil', 'മയ്യഴിപ്പുഴയുടെ തീരങ്ങളിൽ'), ('M. Mukundan', 'എം. മുകുന്ദൻ')),
    (('Aadujeevitham', 'ആടുജീവിതം'), ('Benyamin', 'ബെന്യാമിൻ')),
    (('Ramanan', 'രമണൻ'), ('Changampuzha Krishna Pillai', 'ചങ്ങമ്പുഴ കൃഷ്ണപിള്ള')),
    (('Kundalatha', 'കുന്ദലത'), ('Appu Nedungadi', 'അപ്പു നെടുങ്ങാടി')),
    (('Jathikkummi', 'ജാതിക്കുമ്മി'), ('Pandit K. P. Karuppan', 'പണ്ഡിറ്റ് കെ.പി. കറുപ്പൻ')),
    (('Adukkalayil Ninnu Arangathekku', 'അടുക്കളയിൽ നിന്ന് അരങ്ങത്തേക്ക്'), ('V. T. Bhattathiripad', 'വി.ടി. ഭട്ടതിരിപ്പാട്')),
    (('Atmopadesa Satakam', 'ആത്മോപദേശ ശതകം'), ('Sree Narayana Guru', 'ശ്രീനാരായണ ഗുരു')),
    (('Daiva Dasakam', 'ദൈവദശകം'), ('Sree Narayana Guru', 'ശ്രീനാരായണ ഗുരു')),
    (('Vedadhikara Nirupanam', 'വേദാധികാര നിരൂപണം'), ('Chattampi Swamikal', 'ചട്ടമ്പി സ്വാമികൾ')),
]

# --------------------------------------------------------- Renaissance
ORGS = [
    (('SNDP Yogam', 'എസ്.എൻ.ഡി.പി. യോഗം'), ('Sree Narayana Guru', 'ശ്രീനാരായണ ഗുരു')),
    (('Sadhu Jana Paripalana Sangham', 'സാധുജന പരിപാലന സംഘം'), ('Ayyankali', 'അയ്യങ്കാളി')),
    (('Nair Service Society', 'നായർ സർവീസ് സൊസൈറ്റി'), ('Mannathu Padmanabhan', 'മന്നത്ത് പത്മനാഭൻ')),
    (('Samathva Samajam', 'സമത്വസമാജം'), ('Vaikunda Swamikal', 'വൈകുണ്ഠ സ്വാമികൾ')),
    (('Atmavidya Sangham', 'ആത്മവിദ്യാസംഘം'), ('Vagbhatananda', 'വാഗ്ഭടാനന്ദൻ')),
    (('Prathyaksha Raksha Daiva Sabha', 'പ്രത്യക്ഷ രക്ഷാ ദൈവസഭ'), ('Poikayil Yohannan', 'പൊയ്കയിൽ യോഹന്നാൻ')),
    (('Araya Samajam', 'അരയ സമാജം'), ('Pandit K. P. Karuppan', 'പണ്ഡിറ്റ് കെ.പി. കറുപ്പൻ')),
    (('Ananda Mahasabha', 'ആനന്ദമഹാസഭ'), ('Brahmananda Swami Sivayogi', 'ബ്രഹ്മാനന്ദ ശിവയോഗി')),
]
EVENTS = [
    (('Vaikom Satyagraha', 'വൈക്കം സത്യാഗ്രഹം'), '1924'), (('Guruvayur Satyagraha', 'ഗുരുവായൂർ സത്യാഗ്രഹം'), '1931'),
    (('Temple Entry Proclamation', 'ക്ഷേത്രപ്രവേശന വിളംബരം'), '1936'), (('Malayali Memorial', 'മലയാളി മെമ്മോറിയൽ'), '1891'),
    (('Ezhava Memorial', 'ഈഴവ മെമ്മോറിയൽ'), '1896'), (('Punnapra-Vayalar uprising', 'പുന്നപ്ര-വയലാർ സമരം'), '1946'),
    (('Kayyur struggle', 'കയ്യൂർ സമരം'), '1941'), (('Malabar Rebellion', 'മലബാർ കലാപം'), '1921'),
    (('Attingal Revolt', 'ആറ്റിങ്ങൽ കലാപം'), '1721'), (('Kurichya Revolt', 'കുറിച്യ കലാപം'), '1812'),
    (('Aruvippuram consecration by Sree Narayana Guru', 'ശ്രീനാരായണ ഗുരുവിന്റെ അരുവിപ്പുറം പ്രതിഷ്ഠ'), '1888'),
    (('Founding of the SNDP Yogam', 'എസ്.എൻ.ഡി.പി. യോഗത്തിന്റെ രൂപീകരണം'), '1903'),
    (('Founding of the Nair Service Society', 'നായർ സർവീസ് സൊസൈറ്റിയുടെ രൂപീകരണം'), '1914'),
    (('Payyanur Salt Satyagraha', 'പയ്യന്നൂർ ഉപ്പുസത്യാഗ്രഹം'), '1930'), (('Battle of Colachel', 'കുളച്ചൽ യുദ്ധം'), '1741'),
    (('Kundara Proclamation', 'കുണ്ടറ വിളംബരം'), '1809'), (('Villuvandi Samaram of Ayyankali', 'അയ്യങ്കാളിയുടെ വില്ലുവണ്ടി സമരം'), '1893'),
]
RENAISSANCE = [
    (('Who issued the Temple Entry Proclamation of 1936?', '1936-ലെ ക്ഷേത്രപ്രവേശന വിളംബരം പുറപ്പെടുവിച്ചതാര്?'),
     ('Sree Chithira Thirunal Balarama Varma', 'ശ്രീ ചിത്തിര തിരുനാൾ ബാലരാമവർമ്മ'),
     [('Marthanda Varma', 'മാർത്താണ്ഡവർമ്മ'), ('Swathi Thirunal', 'സ്വാതി തിരുനാൾ'), ('Sakthan Thampuran', 'ശക്തൻ തമ്പുരാൻ')], None),
    (('Who is known as Kerala Gandhi?', 'കേരള ഗാന്ധി എന്നറിയപ്പെടുന്നതാര്?'), ('K. Kelappan', 'കെ. കേളപ്പൻ'),
     [('Mannathu Padmanabhan', 'മന്നത്ത് പത്മനാഭൻ'), ('A. K. Gopalan', 'എ.കെ. ഗോപാലൻ'), ('T. K. Madhavan', 'ടി.കെ. മാധവൻ')],
     ('K. Kelappan led the Guruvayur Satyagraha (1931).', 'ഗുരുവായൂർ സത്യാഗ്രഹം (1931) നയിച്ചത് കെ. കേളപ്പനാണ്.')),
    (('Who led the Guruvayur Satyagraha?', 'ഗുരുവായൂർ സത്യാഗ്രഹത്തിന് നേതൃത്വം നൽകിയതാര്?'), ('K. Kelappan', 'കെ. കേളപ്പൻ'),
     [('Ayyankali', 'അയ്യങ്കാളി'), ('Sree Narayana Guru', 'ശ്രീനാരായണ ഗുരു'), ('Chattampi Swamikal', 'ചട്ടമ്പി സ്വാമികൾ')], None),
    (('Who is known as Kerala Simham?', 'കേരളസിംഹം എന്നറിയപ്പെടുന്നതാര്?'), ('Pazhassi Raja', 'പഴശ്ശിരാജ'),
     [('Velu Thampi Dalawa', 'വേലുത്തമ്പി ദളവ'), ('Marthanda Varma', 'മാർത്താണ്ഡവർമ്മ'), ('Sakthan Thampuran', 'ശക്തൻ തമ്പുരാൻ')], None),
    (('Who issued the Kundara Proclamation?', 'കുണ്ടറ വിളംബരം പുറപ്പെടുവിച്ചതാര്?'), ('Velu Thampi Dalawa', 'വേലുത്തമ്പി ദളവ'),
     [('Pazhassi Raja', 'പഴശ്ശിരാജ'), ('Marthanda Varma', 'മാർത്താണ്ഡവർമ്മ'), ('Paliath Achan', 'പാലിയത്തച്ചൻ')], None),
    (('Which ruler of Travancore defeated the Dutch at Colachel in 1741?', '1741-ൽ കുളച്ചലിൽ ഡച്ചുകാരെ തോൽപ്പിച്ച തിരുവിതാംകൂർ രാജാവ്?'),
     ('Marthanda Varma', 'മാർത്താണ്ഡവർമ്മ'),
     [('Swathi Thirunal', 'സ്വാതി തിരുനാൾ'), ('Dharma Raja', 'ധർമ്മരാജ'), ('Ayilyam Thirunal', 'ആയില്യം തിരുനാൾ')], None),
    (('Who founded the newspaper Swadeshabhimani in 1905?', '1905-ൽ സ്വദേശാഭിമാനി പത്രം സ്ഥാപിച്ചതാര്?'), ('Vakkom Moulavi', 'വക്കം മൗലവി'),
     [('K. Ramakrishna Pillai', 'കെ. രാമകൃഷ്ണപിള്ള'), ('Kandathil Varghese Mappillai', 'കണ്ടത്തിൽ വർഗീസ് മാപ്പിള'), ('C. Krishnan', 'സി. കൃഷ്ണൻ')],
     ('Vakkom Moulavi founded it; K. Ramakrishna Pillai was its famous editor.', 'വക്കം മൗലവി സ്ഥാപിച്ചു; കെ. രാമകൃഷ്ണപിള്ള പ്രശസ്തനായ പത്രാധിപരായിരുന്നു.')),
    (('Which leader was given the title Bharata Kesari?', 'ഭാരതകേസരി എന്ന ബഹുമതി ലഭിച്ച നേതാവ്?'), ('Mannathu Padmanabhan', 'മന്നത്ത് പത്മനാഭൻ'),
     [('K. Kelappan', 'കെ. കേളപ്പൻ'), ('Ayyankali', 'അയ്യങ്കാളി'), ('Sahodaran Ayyappan', 'സഹോദരൻ അയ്യപ്പൻ')], None),
]

# ------------------------------------------------------------------ India
STATES = [
    (('Arunachal Pradesh', 'അരുണാചൽ പ്രദേശ്'), ('Itanagar', 'ഇറ്റാനഗർ')), (('Assam', 'അസം'), ('Dispur', 'ദിസ്പൂർ')),
    (('Bihar', 'ബിഹാർ'), ('Patna', 'പട്ന')), (('Chhattisgarh', 'ഛത്തീസ്ഗഢ്'), ('Raipur', 'റായ്പൂർ')), (('Goa', 'ഗോവ'), ('Panaji', 'പനാജി')),
    (('Gujarat', 'ഗുജറാത്ത്'), ('Gandhinagar', 'ഗാന്ധിനഗർ')), (('Himachal Pradesh', 'ഹിമാചൽ പ്രദേശ്'), ('Shimla', 'ഷിംല')),
    (('Jharkhand', 'ഝാർഖണ്ഡ്'), ('Ranchi', 'റാഞ്ചി')), (('Karnataka', 'കർണാടക'), ('Bengaluru', 'ബെംഗളൂരു')),
    (('Madhya Pradesh', 'മധ്യപ്രദേശ്'), ('Bhopal', 'ഭോപ്പാൽ')), (('Maharashtra', 'മഹാരാഷ്ട്ര'), ('Mumbai', 'മുംബൈ')),
    (('Manipur', 'മണിപ്പൂർ'), ('Imphal', 'ഇംഫാൽ')), (('Meghalaya', 'മേഘാലയ'), ('Shillong', 'ഷില്ലോങ്')), (('Mizoram', 'മിസോറം'), ('Aizawl', 'ഐസോൾ')),
    (('Nagaland', 'നാഗാലാൻഡ്'), ('Kohima', 'കൊഹിമ')), (('Odisha', 'ഒഡീഷ'), ('Bhubaneswar', 'ഭുവനേശ്വർ')), (('Rajasthan', 'രാജസ്ഥാൻ'), ('Jaipur', 'ജയ്പൂർ')),
    (('Sikkim', 'സിക്കിം'), ('Gangtok', 'ഗാങ്ടോക്')), (('Tamil Nadu', 'തമിഴ്നാട്'), ('Chennai', 'ചെന്നൈ')), (('Telangana', 'തെലങ്കാന'), ('Hyderabad', 'ഹൈദരാബാദ്')),
    (('Tripura', 'ത്രിപുര'), ('Agartala', 'അഗർത്തല')), (('Uttar Pradesh', 'ഉത്തർപ്രദേശ്'), ('Lucknow', 'ലഖ്നൗ')),
    (('West Bengal', 'പശ്ചിമ ബംഗാൾ'), ('Kolkata', 'കൊൽക്കത്ത')),
]
ARTICLES = [
    (('Equality before law', 'നിയമത്തിനു മുന്നിൽ സമത്വം'), '14'), (('Abolition of untouchability', 'അയിത്ത നിർമ്മാർജ്ജനം'), '17'),
    (('Protection of life and personal liberty', 'ജീവനും വ്യക്തിസ്വാതന്ത്ര്യത്തിനുമുള്ള സംരക്ഷണം'), '21'),
    (('Right to education', 'വിദ്യാഭ്യാസത്തിനുള്ള അവകാശം'), '21A'),
    (('Right to constitutional remedies', 'ഭരണഘടനാപരമായ പരിഹാരങ്ങൾക്കുള്ള അവകാശം'), '32'),
    (('Fundamental duties', 'മൗലിക കടമകൾ'), '51A'), (('National Emergency', 'ദേശീയ അടിയന്തരാവസ്ഥ'), '352'),
    (('President’s Rule in a state', 'സംസ്ഥാനത്തെ രാഷ്ട്രപതി ഭരണം'), '356'), (('Financial Emergency', 'സാമ്പത്തിക അടിയന്തരാവസ്ഥ'), '360'),
    (('Amending the Constitution', 'ഭരണഘടനാ ഭേദഗതി'), '368'), (('Election Commission', 'തിരഞ്ഞെടുപ്പ് കമ്മീഷൻ'), '324'),
    (('Finance Commission', 'ധനകാര്യ കമ്മീഷൻ'), '280'), (('Official language of the Union', 'യൂണിയന്റെ ഔദ്യോഗിക ഭാഷ'), '343'),
    (('Village panchayats', 'ഗ്രാമപഞ്ചായത്തുകൾ'), '40'), (('Uniform civil code', 'ഏകീകൃത സിവിൽ കോഡ്'), '44'),
    (('Definition of a money bill', 'ധന ബില്ലിന്റെ നിർവചനം'), '110'), (('President’s power to pardon', 'രാഷ്ട്രപതിയുടെ മാപ്പുനൽകാനുള്ള അധികാരം'), '72'),
    (('Comptroller and Auditor General', 'കംട്രോളർ ആൻഡ് ഓഡിറ്റർ ജനറൽ'), '148'), (('Attorney General of India', 'ഇന്ത്യയുടെ അറ്റോർണി ജനറൽ'), '76'),
]
INDIA_YEARS = [
    (('Battle of Plassey', 'പ്ലാസി യുദ്ധം'), '1757'), (('Battle of Buxar', 'ബക്സാർ യുദ്ധം'), '1764'),
    (('First Battle of Panipat', 'ഒന്നാം പാനിപ്പത്ത് യുദ്ധം'), '1526'), (('Founding of the Indian National Congress', 'ഇന്ത്യൻ നാഷണൽ കോൺഗ്രസിന്റെ രൂപീകരണം'), '1885'),
    (('Partition of Bengal', 'ബംഗാൾ വിഭജനം'), '1905'), (('Jallianwala Bagh massacre', 'ജാലിയൻവാലാബാഗ് കൂട്ടക്കൊല'), '1919'),
    (('Dandi March', 'ദണ്ഡി യാത്ര'), '1930'), (('Quit India Movement', 'ക്വിറ്റ് ഇന്ത്യാ സമരം'), '1942'),
    (('Champaran Satyagraha', 'ചമ്പാരൻ സത്യാഗ്രഹം'), '1917'), (('Chauri Chaura incident', 'ചൗരി ചൗരാ സംഭവം'), '1922'),
    (('Poona Pact', 'പൂനാ ഉടമ്പടി'), '1932'), (('Lucknow Pact', 'ലഖ്നൗ ഉടമ്പടി'), '1916'),
    (('Founding of the Muslim League', 'മുസ്ലീം ലീഗിന്റെ രൂപീകരണം'), '1906'),
]
NATIONAL = [
    (('National animal', 'ദേശീയ മൃഗം'), ('Tiger', 'കടുവ')), (('National bird', 'ദേശീയ പക്ഷി'), ('Peacock', 'മയിൽ')),
    (('National flower', 'ദേശീയ പുഷ്പം'), ('Lotus', 'താമര')), (('National tree', 'ദേശീയ വൃക്ഷം'), ('Banyan', 'പേരാൽ')),
    (('National aquatic animal', 'ദേശീയ ജലജീവി'), ('Ganges river dolphin', 'ഗംഗാ ഡോൾഫിൻ')),
    (('National heritage animal', 'ദേശീയ പൈതൃക മൃഗം'), ('Elephant', 'ആന')), (('National fruit', 'ദേശീയ ഫലം'), ('Mango', 'മാങ്ങ')),
]
INDIA = [
    (('Who is called the father of the Indian Constitution?', 'ഇന്ത്യൻ ഭരണഘടനയുടെ ശില്പി എന്നറിയപ്പെടുന്നതാര്?'), ('B. R. Ambedkar', 'ബി.ആർ. അംബേദ്കർ'),
     [('Jawaharlal Nehru', 'ജവഹർലാൽ നെഹ്റു'), ('Rajendra Prasad', 'രാജേന്ദ്രപ്രസാദ്'), ('Sardar Vallabhbhai Patel', 'സർദാർ വല്ലഭായ് പട്ടേൽ')], None),
    (('Who was the first President of India?', 'ഇന്ത്യയുടെ ആദ്യ രാഷ്ട്രപതി ആര്?'), ('Rajendra Prasad', 'രാജേന്ദ്രപ്രസാദ്'),
     [('S. Radhakrishnan', 'എസ്. രാധാകൃഷ്ണൻ'), ('Zakir Husain', 'സക്കീർ ഹുസൈൻ'), ('V. V. Giri', 'വി.വി. ഗിരി')], None),
    (('Who was the first Prime Minister of India?', 'ഇന്ത്യയുടെ ആദ്യ പ്രധാനമന്ത്രി ആര്?'), ('Jawaharlal Nehru', 'ജവഹർലാൽ നെഹ്റു'),
     [('Sardar Vallabhbhai Patel', 'സർദാർ വല്ലഭായ് പട്ടേൽ'), ('Lal Bahadur Shastri', 'ലാൽ ബഹദൂർ ശാസ്ത്രി'), ('Indira Gandhi', 'ഇന്ദിരാഗാന്ധി')], None),
    (('Who was the first Malayali to become President of India?', 'ഇന്ത്യയുടെ രാഷ്ട്രപതിയായ ആദ്യ മലയാളി ആര്?'), ('K. R. Narayanan', 'കെ.ആർ. നാരായണൻ'),
     [('V. K. Krishna Menon', 'വി.കെ. കൃഷ്ണമേനോൻ'), ('C. Achutha Menon', 'സി. അച്യുതമേനോൻ'), ('E. M. S. Namboodiripad', 'ഇ.എം.എസ്. നമ്പൂതിരിപ്പാട്')], None),
    (('Who wrote India’s national anthem?', 'ഇന്ത്യയുടെ ദേശീയഗാനം എഴുതിയതാര്?'), ('Rabindranath Tagore', 'രവീന്ദ്രനാഥ ടാഗോർ'),
     [('Bankim Chandra Chattopadhyay', 'ബങ്കിം ചന്ദ്ര ചാറ്റർജി'), ('Muhammad Iqbal', 'മുഹമ്മദ് ഇഖ്ബാൽ'), ('Sarojini Naidu', 'സരോജിനി നായിഡു')], None),
    (('Who wrote India’s national song, Vande Mataram?', 'ദേശീയഗീതമായ വന്ദേമാതരം എഴുതിയതാര്?'), ('Bankim Chandra Chattopadhyay', 'ബങ്കിം ചന്ദ്ര ചാറ്റർജി'),
     [('Rabindranath Tagore', 'രവീന്ദ്രനാഥ ടാഗോർ'), ('Muhammad Iqbal', 'മുഹമ്മദ് ഇഖ്ബാൽ'), ('Sarojini Naidu', 'സരോജിനി നായിഡു')], None),
    (('When did the Constitution of India come into force?', 'ഇന്ത്യൻ ഭരണഘടന നിലവിൽ വന്നത് എന്ന്?'), ('26 January 1950', '1950 ജനുവരി 26'),
     [('15 August 1947', '1947 ഓഗസ്റ്റ് 15'), ('26 November 1949', '1949 നവംബർ 26'), ('26 January 1947', '1947 ജനുവരി 26')], None),
    (('Which is the longest river in India?', 'ഇന്ത്യയിലെ ഏറ്റവും നീളം കൂടിയ നദി ഏത്?'), ('Ganga', 'ഗംഗ'),
     [('Godavari', 'ഗോദാവരി'), ('Brahmaputra', 'ബ്രഹ്മപുത്ര'), ('Yamuna', 'യമുന')], None),
    (('Which is the largest state of India by area?', 'വിസ്തീർണ്ണത്തിൽ ഇന്ത്യയിലെ ഏറ്റവും വലിയ സംസ്ഥാനം ഏത്?'), ('Rajasthan', 'രാജസ്ഥാൻ'),
     [('Madhya Pradesh', 'മധ്യപ്രദേശ്'), ('Maharashtra', 'മഹാരാഷ്ട്ര'), ('Uttar Pradesh', 'ഉത്തർപ്രദേശ്')], None),
    (('Which is the smallest state of India by area?', 'വിസ്തീർണ്ണത്തിൽ ഇന്ത്യയിലെ ഏറ്റവും ചെറിയ സംസ്ഥാനം ഏത്?'), ('Goa', 'ഗോവ'),
     [('Sikkim', 'സിക്കിം'), ('Tripura', 'ത്രിപുര'), ('Kerala', 'കേരളം')], None),
    (('Who led the Dandi March?', 'ദണ്ഡി യാത്ര നയിച്ചതാര്?'), ('Mahatma Gandhi', 'മഹാത്മാഗാന്ധി'),
     [('Jawaharlal Nehru', 'ജവഹർലാൽ നെഹ്റു'), ('Subhas Chandra Bose', 'സുഭാഷ് ചന്ദ്രബോസ്'), ('Bal Gangadhar Tilak', 'ബാലഗംഗാധര തിലകൻ')], None),
]

# ---------------------------------------------------------------- Science
VITAMINS = [
    (('Vitamin A', 'ജീവകം എ'), ('Night blindness', 'നിശാന്ധത')), (('Vitamin B1', 'ജീവകം ബി1'), ('Beriberi', 'ബെറിബെറി')),
    (('Vitamin B3', 'ജീവകം ബി3'), ('Pellagra', 'പെല്ലാഗ്ര')), (('Vitamin C', 'ജീവകം സി'), ('Scurvy', 'സ്കർവി')),
    (('Vitamin D', 'ജീവകം ഡി'), ('Rickets', 'റിക്കറ്റ്സ്')), (('Vitamin K', 'ജീവകം കെ'), ('Blood not clotting', 'രക്തം കട്ടപിടിക്കാതിരിക്കൽ')),
]
UNITS = [
    (('Force', 'ബലം'), ('Newton', 'ന്യൂട്ടൺ')), (('Energy', 'ഊർജ്ജം'), ('Joule', 'ജൂൾ')), (('Power', 'പവർ'), ('Watt', 'വാട്ട്')),
    (('Pressure', 'മർദ്ദം'), ('Pascal', 'പാസ്കൽ')), (('Electric current', 'വൈദ്യുതപ്രവാഹം'), ('Ampere', 'ആമ്പിയർ')),
    (('Electrical resistance', 'വൈദ്യുതപ്രതിരോധം'), ('Ohm', 'ഓം')), (('Frequency', 'ആവൃത്തി'), ('Hertz', 'ഹെർട്സ്')),
    (('Electric charge', 'വൈദ്യുതചാർജ്'), ('Coulomb', 'കൂളോം')), (('Temperature', 'താപനില'), ('Kelvin', 'കെൽവിൻ')),
    (('Potential difference', 'പൊട്ടൻഷ്യൽ വ്യത്യാസം'), ('Volt', 'വോൾട്ട്')),
]
INSTRUMENTS = [
    (('Barometer', 'ബാരോമീറ്റർ'), ('Atmospheric pressure', 'അന്തരീക്ഷമർദ്ദം')), (('Hygrometer', 'ഹൈഗ്രോമീറ്റർ'), ('Humidity', 'ആർദ്രത')),
    (('Anemometer', 'അനിമോമീറ്റർ'), ('Wind speed', 'കാറ്റിന്റെ വേഗത')), (('Seismograph', 'സീസ്മോഗ്രാഫ്'), ('Earthquakes', 'ഭൂകമ്പങ്ങൾ')),
    (('Lactometer', 'ലാക്ടോമീറ്റർ'), ('Purity of milk', 'പാലിന്റെ ശുദ്ധി')), (('Sphygmomanometer', 'സ്ഫിഗ്മോമാനോമീറ്റർ'), ('Blood pressure', 'രക്തസമ്മർദ്ദം')),
    (('Ammeter', 'അമ്മീറ്റർ'), ('Electric current', 'വൈദ്യുതപ്രവാഹം')), (('Altimeter', 'ആൾട്ടിമീറ്റർ'), ('Altitude', 'ഉയരം')),
    (('Rain gauge', 'മഴമാപിനി'), ('Rainfall', 'മഴയുടെ അളവ്')),
]
COMPOUNDS = [
    (('Common salt', 'കറിയുപ്പ്'), ('Sodium chloride', 'സോഡിയം ക്ലോറൈഡ്')), (('Baking soda', 'അപ്പക്കാരം'), ('Sodium bicarbonate', 'സോഡിയം ബൈകാർബണേറ്റ്')),
    (('Washing soda', 'അലക്കുകാരം'), ('Sodium carbonate', 'സോഡിയം കാർബണേറ്റ്')), (('Laughing gas', 'ചിരിപ്പിക്കുന്ന വാതകം'), ('Nitrous oxide', 'നൈട്രസ് ഓക്സൈഡ്')),
    (('Marsh gas', 'ചതുപ്പുവാതകം'), ('Methane', 'മീഥെയ്ൻ')), (('Dry ice', 'ഡ്രൈ ഐസ്'), ('Solid carbon dioxide', 'ഖര കാർബൺ ഡൈ ഓക്സൈഡ്')),
    (('Blue vitriol', 'തുരിശ്'), ('Copper sulphate', 'കോപ്പർ സൾഫേറ്റ്')),
]
SCIENCE = [
    (('Which is the largest organ of the human body?', 'മനുഷ്യശരീരത്തിലെ ഏറ്റവും വലിയ അവയവം ഏത്?'), ('Skin', 'ത്വക്ക്'),
     [('Liver', 'കരൾ'), ('Lungs', 'ശ്വാസകോശം'), ('Brain', 'മസ്തിഷ്കം')], None),
    (('Which is the largest gland of the human body?', 'മനുഷ്യശരീരത്തിലെ ഏറ്റവും വലിയ ഗ്രന്ഥി ഏത്?'), ('Liver', 'കരൾ'),
     [('Pancreas', 'ആഗ്നേയഗ്രന്ഥി'), ('Thyroid', 'തൈറോയ്ഡ്'), ('Pituitary', 'പിറ്റ്യൂട്ടറി')], None),
    (('Which is the smallest bone in the human body?', 'മനുഷ്യശരീരത്തിലെ ഏറ്റവും ചെറിയ അസ്ഥി ഏത്?'), ('Stapes', 'സ്റ്റേപ്പിസ്'),
     [('Femur', 'തുടയെല്ല്'), ('Patella', 'മുട്ടുചിരട്ട'), ('Radius', 'റേഡിയസ്')], None),
    (('Which is the longest bone in the human body?', 'മനുഷ്യശരീരത്തിലെ ഏറ്റവും നീളം കൂടിയ അസ്ഥി ഏത്?'), ('Femur', 'തുടയെല്ല്'),
     [('Stapes', 'സ്റ്റേപ്പിസ്'), ('Tibia', 'ടിബിയ'), ('Humerus', 'ഹ്യൂമറസ്')], None),
    (('How many bones does an adult human have?', 'പ്രായപൂർത്തിയായ മനുഷ്യന്റെ ശരീരത്തിൽ എത്ര അസ്ഥികളുണ്ട്?'), 206, [208, 300, 212], None),
    (('What is normal human body temperature?', 'മനുഷ്യന്റെ സാധാരണ ശരീരതാപനില എത്ര?'), '37 °C', ['35 °C', '40 °C', '98 °C'], None),
    (('Which pigment makes blood red?', 'രക്തത്തിന് ചുവപ്പുനിറം നൽകുന്ന വർണ്ണകം ഏത്?'), ('Haemoglobin', 'ഹീമോഗ്ലോബിൻ'),
     [('Chlorophyll', 'ഹരിതകം'), ('Melanin', 'മെലാനിൻ'), ('Keratin', 'കെരാറ്റിൻ')], None),
    (('Which blood cells fight infection?', 'രോഗാണുക്കളെ ചെറുക്കുന്ന രക്തകോശങ്ങൾ ഏവ?'), ('White blood cells', 'ശ്വേതരക്താണുക്കൾ'),
     [('Red blood cells', 'അരുണരക്താണുക്കൾ'), ('Platelets', 'പ്ലേറ്റ്ലെറ്റുകൾ'), ('Plasma', 'പ്ലാസ്മ')], None),
    (('Which planet is called the Red Planet?', 'ചുവന്ന ഗ്രഹം എന്നറിയപ്പെടുന്നത് ഏത്?'), ('Mars', 'ചൊവ്വ'),
     [('Jupiter', 'വ്യാഴം'), ('Venus', 'ശുക്രൻ'), ('Mercury', 'ബുധൻ')], None),
    (('Which is the largest planet in the solar system?', 'സൗരയൂഥത്തിലെ ഏറ്റവും വലിയ ഗ്രഹം ഏത്?'), ('Jupiter', 'വ്യാഴം'),
     [('Saturn', 'ശനി'), ('Earth', 'ഭൂമി'), ('Neptune', 'നെപ്റ്റ്യൂൺ')], None),
    (('Which planet is closest to the Sun?', 'സൂര്യനോട് ഏറ്റവും അടുത്ത ഗ്രഹം ഏത്?'), ('Mercury', 'ബുധൻ'),
     [('Venus', 'ശുക്രൻ'), ('Mars', 'ചൊവ്വ'), ('Earth', 'ഭൂമി')], None),
    (('Which gas do plants take in for photosynthesis?', 'പ്രകാശസംശ്ലേഷണത്തിന് സസ്യങ്ങൾ സ്വീകരിക്കുന്ന വാതകം ഏത്?'), ('Carbon dioxide', 'കാർബൺ ഡൈ ഓക്സൈഡ്'),
     [('Oxygen', 'ഓക്സിജൻ'), ('Nitrogen', 'നൈട്രജൻ'), ('Hydrogen', 'ഹൈഡ്രജൻ')], None),
    (('Which gas makes up most of the air?', 'വായുവിൽ ഏറ്റവും കൂടുതലുള്ള വാതകം ഏത്?'), ('Nitrogen', 'നൈട്രജൻ'),
     [('Oxygen', 'ഓക്സിജൻ'), ('Carbon dioxide', 'കാർബൺ ഡൈ ഓക്സൈഡ്'), ('Argon', 'ആർഗൺ')], None),
    (('What is the chemical formula of water?', 'ജലത്തിന്റെ രാസസൂത്രം എന്ത്?'), 'H₂O', ['CO₂', 'H₂O₂', 'O₂'], None),
]


# ------------------------------------------------------------------ Maths
DAYS = [('Monday', 'തിങ്കളാഴ്ച'), ('Tuesday', 'ചൊവ്വാഴ്ച'), ('Wednesday', 'ബുധനാഴ്ച'), ('Thursday', 'വ്യാഴാഴ്ച'),
        ('Friday', 'വെള്ളിയാഴ്ച'), ('Saturday', 'ശനിയാഴ്ച'), ('Sunday', 'ഞായറാഴ്ച')]


def days(n):
    return (f'{n} days', f'{n} ദിവസം')


def maths(r):
    out = []
    m = lambda lvl, sub, p, right, wrongs, why: out.append(q(lvl, 'maths', sub, p, right, wrongs, why))
    for _ in range(60):
        p = r.choice([5, 10, 20, 25, 50, 75])
        n = r.choice(range(40, 1001, 20))
        a = num(p * n / 100)
        m(1, 'percentage', (f'What is {p}% of {n}?', f'{n}-ന്റെ {p}% എത്ര?'), a,
          [num(p * n / 100 * f) for f in (2, 0.5, 1.5, 3)], f'{p} × {n} ÷ 100 = {a}')
    for _ in range(50):
        cp = r.choice(range(100, 1001, 20))
        p = r.choice([10, 20, 25, 50])
        sp = cp * (100 + p) // 100
        m(2, 'profit', (f'An article bought for ₹{cp} is sold for ₹{sp}. What is the profit percent?',
                        f'₹{cp}-ന് വാങ്ങിയ സാധനം ₹{sp}-ന് വിറ്റാൽ ലാഭശതമാനം എത്ര?'),
          f'{p}%', [f'{x}%' for x in (p + 5, p * 2, p + 10, p - 5)], f'({sp} − {cp}) ÷ {cp} × 100 = {p}%')
    for _ in range(50):
        pr = r.choice(range(1000, 10001, 500))
        rate = r.choice([5, 6, 8, 10, 12])
        t = r.choice([2, 3, 4, 5])
        si = pr * rate * t // 100
        m(1, 'interest', (f'What is the simple interest on ₹{pr} at {rate}% a year for {t} years?',
                          f'₹{pr}-ന് {rate}% നിരക്കിൽ {t} വർഷത്തേക്കുള്ള സാധാരണ പലിശ എത്ര?'),
          f'₹{si}', [f'₹{x}' for x in (si // t, si * 2, si + pr * rate // 100, si - pr * rate // 100)], f'{pr} × {rate} × {t} ÷ 100 = {si}')
    for _ in range(50):
        xs = [r.randint(10, 60) for _ in range(5)]
        xs[0] += (5 - sum(xs) % 5) % 5
        a = sum(xs) // 5
        lst = ', '.join(map(str, xs))
        m(1, 'average', (f'What is the average of {lst}?', f'{lst} എന്നിവയുടെ ശരാശരി എത്ര?'), a, [a + 1, a - 2, a + 3, a + 5],
          f'{sum(xs)} ÷ 5 = {a}')
    for _ in range(50):
        a, b = r.choice([(1, 2), (2, 3), (3, 4), (2, 5), (3, 5), (4, 5)])
        n = (a + b) * r.randint(10, 100)
        s = n * a // (a + b)
        m(2, 'ratio', (f'₹{n} is shared between A and B in the ratio {a}:{b}. How much does A get?',
                       f'₹{n} A-യ്ക്കും B-യ്ക്കും {a}:{b} എന്ന അംശബന്ധത്തിൽ വീതിച്ചാൽ A-യ്ക്ക് എത്ര കിട്ടും?'),
          f'₹{s}', [f'₹{x}' for x in (n - s, n // 2, s + n // (a + b), s - n // (a + b))], f'{n} × {a}/{a + b} = {s}')
    for a in range(4, 31):
        for b in range(a + 1, 61):
            if (a * b) % (a + b) or r.random() > 0.4:
                continue
            t = a * b // (a + b)
            m(2, 'time and work', (f'A can finish a job in {a} days and B in {b} days. Working together, how long will they take?',
                                   f'A ഒരു ജോലി {a} ദിവസം കൊണ്ടും B {b} ദിവസം കൊണ്ടും തീർക്കും. ഇരുവരും ചേർന്നാൽ എത്ര ദിവസം കൊണ്ട് തീർക്കും?'),
              days(t), [days(x) for x in ((a + b) // 2, t + 2, t + 1, b - a)], f'1/{a} + 1/{b} = 1/{t}')
    for v in range(18, 145, 18):
        ms = v * 5 // 18
        m(1, 'speed', (f'{v} km/h is how many metres per second?', f'{v} കി.മീ/മണിക്കൂർ എത്ര മീറ്റർ/സെക്കൻഡ്?'), f'{ms} m/s',
          [f'{x} m/s' for x in (v * 18 // 5, ms + 5, ms * 2, ms - 2)], f'{v} × 5/18 = {ms}')
    for _ in range(50):
        g = r.choice([2, 3, 4, 5, 6, 8, 12])
        a, b = g * r.randint(2, 10), g * r.randint(2, 10)
        if a == b:
            continue
        h = math.gcd(a, b)
        l = a * b // h
        m(1, 'hcf and lcm', (f'What is the HCF of {a} and {b}?', f'{a}, {b} എന്നിവയുടെ ഉ.സാ.ഘ. എത്ര?'), h, [h * 2, h + 1, min(a, b), h + 3],
          f'HCF = {h}')
        m(2, 'hcf and lcm', (f'What is the LCM of {a} and {b}?', f'{a}, {b} എന്നിവയുടെ ല.സാ.ഗു. എത്ര?'), l, [a * b if a * b != l else l * 2, l + a, l + b, h],
          f'{a} × {b} ÷ {h} = {l}')
    for n in range(11, 60):
        m(1, 'roots', (f'What is the square root of {n * n}?', f'{n * n}-ന്റെ വർഗ്ഗമൂലം എത്ര?'), n, [n + 1, n - 1, n + 2, n * 2], f'{n} × {n} = {n * n}')
    for _ in range(50):
        a, b, c, d = r.randint(10, 60), r.randint(2, 12), r.randint(2, 12), r.randint(1, 30)
        v = a + b * c - d
        m(1, 'simplification', (f'Simplify: {a} + {b} × {c} − {d}', f'ലഘൂകരിക്കുക: {a} + {b} × {c} − {d}'), v,
          [(a + b) * c - d, v + 10, v - b, v + d], f'{b} × {c} = {b * c}; {a} + {b * c} − {d} = {v}')
    for _ in range(40):
        d0 = r.randrange(7)
        n = r.randint(10, 200)
        m(2, 'calendar', (f'If today is {DAYS[d0][0]}, what day will it be {n} days from now?',
                          f'ഇന്ന് {DAYS[d0][1]} ആണെങ്കിൽ {n} ദിവസം കഴിഞ്ഞ് ഏത് ദിവസമായിരിക്കും?'),
          DAYS[(d0 + n) % 7], [DAYS[(d0 + n + k) % 7] for k in (1, -1, 2)],
          (f'{n} = 7 × {n // 7} + {n % 7}', f'{n} = 7 × {n // 7} + {n % 7}'))
    for _ in range(50):
        a, d = r.randint(2, 30), r.randint(2, 12)
        seq = [a + d * i for i in range(6)]
        s = ', '.join(map(str, seq[:5]))
        m(1, 'series', (f'What comes next: {s}, ?', f'അടുത്ത സംഖ്യ ഏത്: {s}, ?'), seq[5], [seq[5] + d, seq[5] - 1, seq[5] + 2],
          (f'Each number goes up by {d}.', f'ഓരോ സംഖ്യയും {d} വീതം കൂടുന്നു.'))
    return out


def generate():
    r = rng(81)
    out = []
    out += table(r, [(k, D[c]) for k, c in PLACES], 2, 'kerala', 'places', ('In which district is {k}?', '{k} ഏത് ജില്ലയിലാണ്?'),
                 ('{k} is in {v} district.', '{k} {v} ജില്ലയിലാണ്.'))
    out += facts(r, KERALA, 'kerala', 'facts', 1)
    out += table(r, BOOKS, 2, 'kerala', 'literature', ('Who wrote “{k}”?', '“{k}” എഴുതിയതാര്?'), ('“{k}” was written by {v}.', '“{k}” എഴുതിയത് {v} ആണ്.'))
    out += table(r, ORGS, 2, 'renaissance', 'leaders', ('Who founded the {k}?', '{k} സ്ഥാപിച്ചതാര്?'), ('The {k} was founded by {v}.', '{k} സ്ഥാപിച്ചത് {v} ആണ്.'),
                 reverse=('Which organisation did {v} found?', '{v} സ്ഥാപിച്ച സംഘടന ഏത്?'))
    out += table(r, EVENTS, 3, 'renaissance', 'events', ('In which year did this happen: {k}?', '{k} നടന്ന വർഷം?'), ('{k}: {v}.', '{k}: {v}.'),
                 reverse=('Which of these happened in {v}?', '{v}-ൽ നടന്നത് ഏത്?'))
    out += facts(r, RENAISSANCE, 'renaissance', 'leaders', 2)
    out += table(r, STATES, 1, 'india', 'states', ('What is the capital of {k}?', '{k} സംസ്ഥാനത്തിന്റെ തലസ്ഥാനം ഏത്?'), ('The capital of {k} is {v}.', '{k} സംസ്ഥാനത്തിന്റെ തലസ്ഥാനം: {v}.'),
                 reverse=('{v} is the capital of which state?', '{v} ഏത് സംസ്ഥാനത്തിന്റെ തലസ്ഥാനമാണ്?'))
    out += table(r, ARTICLES, 3, 'india', 'constitution', ('Which Article of the Constitution deals with: {k}?', 'ഭരണഘടനയുടെ ഏത് അനുച്ഛേദമാണ് {k} സംബന്ധിച്ചത്?'),
                 ('Article {v}: {k}.', 'അനുച്ഛേദം {v}: {k}.'), reverse=('What does Article {v} deal with?', 'അനുച്ഛേദം {v} എന്തിനെക്കുറിച്ചാണ്?'))
    out += table(r, INDIA_YEARS, 2, 'india', 'history', ('In which year did this happen: {k}?', '{k} നടന്ന വർഷം?'), ('{k}: {v}.', '{k}: {v}.'),
                 reverse=('Which of these happened in {v}?', '{v}-ൽ നടന്നത് ഏത്?'))
    out += table(r, NATIONAL, 1, 'india', 'symbols', ('What is India’s {k}?', 'ഇന്ത്യയുടെ {k} ഏത്?'), ('India’s {k}: {v}.', 'ഇന്ത്യയുടെ {k}: {v}.'))
    out += facts(r, INDIA, 'india', 'facts', 1)
    out += table(r, VITAMINS, 1, 'science', 'health', ('Lack of {k} causes which condition?', '{k}-യുടെ അഭാവം മൂലമുണ്ടാകുന്ന രോഗം ഏത്?'),
                 ('Lack of {k} causes {v}.', '{k}-യുടെ അഭാവം മൂലം {v} ഉണ്ടാകുന്നു.'),
                 reverse=('{v} is caused by a lack of which vitamin?', '{v} ഏത് ജീവകത്തിന്റെ അഭാവം മൂലമാണ്?'))
    out += table(r, UNITS, 1, 'science', 'physics', ('What is the SI unit of {k}?', '{k} എന്ന അളവിന്റെ SI യൂണിറ്റ് ഏത്?'), ('The SI unit of {k} is the {v}.', '{k} എന്ന അളവിന്റെ SI യൂണിറ്റ്: {v}.'),
                 reverse=('{v} is the SI unit of what?', '{v} ഏതിന്റെ SI യൂണിറ്റാണ്?'))
    out += table(r, INSTRUMENTS, 2, 'science', 'physics', ('What does a {k} measure?', '{k} അളക്കുന്നത് എന്ത്?'), ('A {k} measures {v}.', '{k} {v} അളക്കുന്നു.'),
                 reverse=('Which instrument measures {v}?', '{v} അളക്കുന്ന ഉപകരണം ഏത്?'))
    out += table(r, COMPOUNDS, 2, 'science', 'chemistry', ('What is the chemical name of {k}?', '{k} എന്ന പദാർത്ഥത്തിന്റെ രാസനാമം എന്ത്?'), ('{k} is {v}.', '{k}: {v}.'),
                 reverse=('{v} is commonly called what?', '{v} സാധാരണയായി അറിയപ്പെടുന്ന പേര്?'))
    out += facts(r, SCIENCE, 'science', 'facts', 1)
    out += maths(r)
    return dedupe(out)


if __name__ == '__main__':
    from common import write
    import collections
    items = generate()
    print('psc', write('psc', items))
    print(collections.Counter(i['topic'].split(':')[0] for i in items), collections.Counter(i['difficulty'] for i in items))
