"""Fact reels for NEET Biology and UPSC from tables of fixed, well-established
facts (no counts or rankings that change over time). Each row gives one
question, often one each way; wrong answers come from other rows of the same
table, and a question is skipped if a wrong answer could also be right."""
from common import dedupe, item, rng

LABEL = {'botany': 'Botany', 'zoology': 'Zoology', 'polity': 'Polity', 'history': 'History',
         'geography': 'Geography', 'economy': 'Economy', 'environment': 'Environment',
         'culture': 'Art & Culture', 'science': 'Science & Tech'}

# ---------------------------------------------------------------- NEET biology
PATHOGENS = [
    ('Typhoid', 'Salmonella typhi'), ('Pneumonia', 'Streptococcus pneumoniae'), ('Cholera', 'Vibrio cholerae'),
    ('Tuberculosis', 'Mycobacterium tuberculosis'), ('Leprosy', 'Mycobacterium leprae'), ('Tetanus', 'Clostridium tetani'),
    ('Diphtheria', 'Corynebacterium diphtheriae'), ('Plague', 'Yersinia pestis'), ('Malaria', 'Plasmodium'),
    ('Amoebiasis', 'Entamoeba histolytica'), ('Ascariasis', 'Ascaris'), ('Filariasis', 'Wuchereria'),
    ('Sleeping sickness', 'Trypanosoma'), ('Kala-azar', 'Leishmania donovani'), ('AIDS', 'HIV'),
    ('Common cold', 'Rhinovirus'), ('Ringworm', 'Trichophyton'),
]
VECTORS = [
    ('Malaria', 'Female Anopheles mosquito'), ('Dengue', 'Aedes mosquito'), ('Filariasis', 'Culex mosquito'),
    ('Sleeping sickness', 'Tsetse fly'), ('Kala-azar', 'Sandfly'), ('Plague', 'Rat flea'),
]
VITAMINS = [
    ('Vitamin A', 'Night blindness'), ('Vitamin B1', 'Beriberi'), ('Vitamin B3', 'Pellagra'),
    ('Vitamin B12', 'Pernicious anaemia'), ('Vitamin C', 'Scurvy'), ('Vitamin D', 'Rickets'),
    ('Vitamin K', 'Poor blood clotting'),
]
HORMONES = [
    ('Insulin', 'Beta cells of the pancreas'), ('Glucagon', 'Alpha cells of the pancreas'), ('Thyroxine', 'Thyroid'),
    ('Parathyroid hormone', 'Parathyroid'), ('Adrenaline', 'Adrenal medulla'), ('Cortisol', 'Adrenal cortex'),
    ('Melatonin', 'Pineal gland'), ('Growth hormone', 'Anterior pituitary'), ('Thymosin', 'Thymus'),
    ('Testosterone', 'Leydig cells of the testis'), ('Progesterone', 'Corpus luteum'), ('hCG', 'Placenta'),
    ('Atrial natriuretic factor', 'Atria of the heart'), ('Gastrin', 'Stomach'), ('Secretin', 'Duodenum'),
]
ORGANELLES = [
    ('Mitochondria', 'Aerobic respiration and ATP production'), ('Ribosome', 'Protein synthesis'),
    ('Lysosome', 'Breaking down material inside the cell'), ('Golgi apparatus', 'Packaging and secreting proteins'),
    ('Chloroplast', 'Photosynthesis'), ('Nucleolus', 'Making ribosomal RNA'), ('Smooth ER', 'Making lipids'),
    ('Centriole', 'Forming spindle fibres in animal cells'), ('Vacuole', 'Storage and keeping cells turgid'),
]
PHYLA = [
    ('Sycon', 'Porifera'), ('Spongilla', 'Porifera'), ('Hydra', 'Cnidaria'), ('Physalia', 'Cnidaria'),
    ('Aurelia', 'Cnidaria'), ('Adamsia', 'Cnidaria'), ('Pleurobrachia', 'Ctenophora'), ('Ctenoplana', 'Ctenophora'),
    ('Taenia', 'Platyhelminthes'), ('Fasciola', 'Platyhelminthes'), ('Planaria', 'Platyhelminthes'),
    ('Ascaris', 'Aschelminthes'), ('Ancylostoma', 'Aschelminthes'), ('Wuchereria', 'Aschelminthes'),
    ('Pheretima', 'Annelida'), ('Nereis', 'Annelida'), ('Hirudinaria', 'Annelida'),
    ('Apis', 'Arthropoda'), ('Bombyx', 'Arthropoda'), ('Limulus', 'Arthropoda'), ('Anopheles', 'Arthropoda'),
    ('Pila', 'Mollusca'), ('Octopus', 'Mollusca'), ('Sepia', 'Mollusca'), ('Loligo', 'Mollusca'),
    ('Asterias', 'Echinodermata'), ('Echinus', 'Echinodermata'), ('Antedon', 'Echinodermata'),
    ('Cucumaria', 'Echinodermata'), ('Balanoglossus', 'Hemichordata'), ('Saccoglossus', 'Hemichordata'),
]
CLASSES = [
    ('Petromyzon', 'Cyclostomata'), ('Myxine', 'Cyclostomata'), ('Scoliodon', 'Chondrichthyes'), ('Pristis', 'Chondrichthyes'),
    ('Trygon', 'Chondrichthyes'), ('Labeo', 'Osteichthyes'), ('Catla', 'Osteichthyes'), ('Hippocampus', 'Osteichthyes'),
    ('Rana', 'Amphibia'), ('Bufo', 'Amphibia'), ('Ichthyophis', 'Amphibia'), ('Salamandra', 'Amphibia'),
    ('Chelone', 'Reptilia'), ('Testudo', 'Reptilia'), ('Naja', 'Reptilia'), ('Crocodilus', 'Reptilia'),
    ('Corvus', 'Aves'), ('Columba', 'Aves'), ('Pavo', 'Aves'), ('Struthio', 'Aves'),
    ('Ornithorhynchus', 'Mammalia'), ('Macropus', 'Mammalia'), ('Pteropus', 'Mammalia'), ('Balaenoptera', 'Mammalia'),
]
FAMILIES = [
    ('Pea', 'Fabaceae'), ('Gram', 'Fabaceae'), ('Soybean', 'Fabaceae'), ('Groundnut', 'Fabaceae'),
    ('Potato', 'Solanaceae'), ('Tomato', 'Solanaceae'), ('Brinjal', 'Solanaceae'), ('Chilli', 'Solanaceae'),
    ('Petunia', 'Solanaceae'), ('Tulip', 'Liliaceae'), ('Aloe', 'Liliaceae'), ('Gloriosa', 'Liliaceae'),
]
SCIENTISTS = [
    ('Gregor Mendel', 'Laws of inheritance'), ('Watson and Crick', 'The DNA double helix'),
    ('Meselson and Stahl', 'Semi-conservative DNA replication'), ('Hershey and Chase', 'DNA as the genetic material'),
    ('Frederick Griffith', 'Bacterial transformation'), ('Charles Darwin', 'Natural selection'),
    ('Hugo de Vries', 'The mutation theory'), ('Thomas Hunt Morgan', 'Linkage in Drosophila'),
    ('Robert Hooke', 'Naming the cell'), ('Rudolf Virchow', 'Cells come from pre-existing cells'),
    ('Singer and Nicolson', 'The fluid mosaic model'), ('Stanley Miller', 'Making amino acids from simple gases'),
    ('R. H. Whittaker', 'The five-kingdom classification'), ('Carolus Linnaeus', 'Binomial nomenclature'),
    ('Alexander Fleming', 'Penicillin'), ('Edward Jenner', 'The smallpox vaccine'),
    ('Joseph Priestley', 'Plants restore air spoiled by a candle'), ('Melvin Calvin', 'The C₃ carbon fixation cycle'),
    ('Hatch and Slack', 'The C₄ pathway'), ('F. W. Went', 'Auxin from oat coleoptile tips'),
    ('E. Kurosawa', 'Gibberellin from the foolish seedling disease'), ('Jacob and Monod', 'The lac operon'),
    ('Alec Jeffreys', 'DNA fingerprinting'), ('Kary Mullis', 'The polymerase chain reaction'),
    ('Karl Landsteiner', 'ABO blood groups'), ('Sutton and Boveri', 'The chromosomal theory of inheritance'),
    ('Oparin and Haldane', 'Chemical origin of life'), ('Paul Ehrlich', 'The rivet popper hypothesis'),
    ('Jan Ingenhousz', 'Light is needed for plants to clean air'), ('Hans Krebs', 'The citric acid cycle'),
]

# --------------------------------------------------------------------- UPSC
CAPITALS = [
    ('Arunachal Pradesh', 'Itanagar'), ('Assam', 'Dispur'), ('Bihar', 'Patna'), ('Chhattisgarh', 'Raipur'),
    ('Goa', 'Panaji'), ('Gujarat', 'Gandhinagar'), ('Himachal Pradesh', 'Shimla'), ('Jharkhand', 'Ranchi'),
    ('Karnataka', 'Bengaluru'), ('Kerala', 'Thiruvananthapuram'), ('Madhya Pradesh', 'Bhopal'),
    ('Maharashtra', 'Mumbai'), ('Manipur', 'Imphal'), ('Meghalaya', 'Shillong'), ('Mizoram', 'Aizawl'),
    ('Nagaland', 'Kohima'), ('Odisha', 'Bhubaneswar'), ('Rajasthan', 'Jaipur'), ('Sikkim', 'Gangtok'),
    ('Tamil Nadu', 'Chennai'), ('Telangana', 'Hyderabad'), ('Tripura', 'Agartala'), ('Uttar Pradesh', 'Lucknow'),
    ('West Bengal', 'Kolkata'),
]
HQ = [
    ('IMF', 'Washington, D.C.'), ('World Bank', 'Washington, D.C.'), ('WTO', 'Geneva'), ('WHO', 'Geneva'),
    ('ILO', 'Geneva'), ('UNHCR', 'Geneva'), ('WIPO', 'Geneva'), ('ITU', 'Geneva'), ('WMO', 'Geneva'),
    ('UNESCO', 'Paris'), ('OECD', 'Paris'), ('FAO', 'Rome'), ('IFAD', 'Rome'), ('World Food Programme', 'Rome'),
    ('UNEP', 'Nairobi'), ('UN-Habitat', 'Nairobi'), ('IAEA', 'Vienna'), ('OPEC', 'Vienna'), ('UNIDO', 'Vienna'),
    ('Interpol', 'Lyon'), ('Asian Development Bank', 'Manila'), ('AIIB', 'Beijing'), ('New Development Bank', 'Shanghai'),
    ('SAARC Secretariat', 'Kathmandu'), ('ASEAN Secretariat', 'Jakarta'), ('NATO', 'Brussels'),
    ('International Court of Justice', 'The Hague'), ('International Criminal Court', 'The Hague'), ('OPCW', 'The Hague'),
    ('IUCN', 'Gland'), ('WWF International', 'Gland'), ('BIMSTEC Secretariat', 'Dhaka'), ('African Union', 'Addis Ababa'),
    ('UNICEF', 'New York'), ('UNDP', 'New York'), ('International Solar Alliance', 'Gurugram'), ('IMO', 'London'),
    ('Commonwealth Secretariat', 'London'), ('ICAO', 'Montreal'), ('Universal Postal Union', 'Bern'),
    ('International Olympic Committee', 'Lausanne'),
]
DANCES = [
    ('Bharatanatyam', 'Tamil Nadu'), ('Kathakali', 'Kerala'), ('Kuchipudi', 'Andhra Pradesh'), ('Odissi', 'Odisha'),
    ('Manipuri', 'Manipur'), ('Sattriya', 'Assam'), ('Garba', 'Gujarat'), ('Bhangra', 'Punjab'),
    ('Lavani', 'Maharashtra'), ('Ghoomar', 'Rajasthan'), ('Cheraw', 'Mizoram'), ('Nati', 'Himachal Pradesh'),
    ('Raut Nacha', 'Chhattisgarh'), ('Dollu Kunitha', 'Karnataka'), ('Karakattam', 'Tamil Nadu'), ('Hojagiri', 'Tripura'),
    ('Kalbelia', 'Rajasthan'), ('Theyyam', 'Kerala'), ('Yakshagana', 'Karnataka'), ('Bihu', 'Assam'),
]
PAINTINGS = [
    ('Madhubani', 'Bihar'), ('Warli', 'Maharashtra'), ('Pattachitra', 'Odisha'), ('Kalamkari', 'Andhra Pradesh'),
    ('Tanjore', 'Tamil Nadu'), ('Gond', 'Madhya Pradesh'), ('Pithora', 'Gujarat'), ('Phad', 'Rajasthan'),
    ('Kalighat', 'West Bengal'), ('Cheriyal scrolls', 'Telangana'), ('Mysore painting', 'Karnataka'),
]
FESTIVALS = [
    ('Onam', 'Kerala'), ('Pongal', 'Tamil Nadu'), ('Hornbill Festival', 'Nagaland'), ('Chapchar Kut', 'Mizoram'),
    ('Wangala', 'Meghalaya'), ('Hemis Festival', 'Ladakh'), ('Thrissur Pooram', 'Kerala'), ('Nuakhai', 'Odisha'),
    ('Chhath', 'Bihar'), ('Lohri', 'Punjab'), ('Kharchi Puja', 'Tripura'), ('Bathukamma', 'Telangana'),
    ('Sekrenyi', 'Nagaland'), ('Rongali Bihu', 'Assam'),
]
ARTICLES = [
    ('Equality before law', '14'), ('Abolition of untouchability', '17'), ('Protection of life and personal liberty', '21'),
    ('Right to education', '21A'), ('Right to constitutional remedies', '32'), ('Uniform civil code', '44'),
    ('Fundamental duties', '51A'), ('President’s power to pardon', '72'), ('Attorney General of India', '76'),
    ('Joint sitting of Parliament', '108'), ('Definition of a money bill', '110'), ('Annual financial statement', '112'),
    ('President’s power to make ordinances', '123'), ('Advisory jurisdiction of the Supreme Court', '143'),
    ('Comptroller and Auditor General', '148'), ('Governor’s power to pardon', '161'), ('Inter-State Council', '263'),
    ('Finance Commission', '280'), ('Right to property as a legal right', '300A'), ('All India Services', '312'),
    ('Election Commission', '324'), ('Official language of the Union', '343'), ('National Emergency', '352'),
    ('President’s Rule in states', '356'), ('Financial Emergency', '360'), ('Amending the Constitution', '368'),
    ('High Courts’ power to issue writs', '226'), ('Abolition of titles', '18'), ('Prohibition of child labour in hazardous work', '24'),
    ('Village panchayats as a Directive Principle', '40'), ('Separation of judiciary from executive', '50'),
]
SCHEDULES = [
    ('List of states and union territories', 'First'), ('Salaries and allowances of officials', 'Second'),
    ('Forms of oaths and affirmations', 'Third'), ('Seats in the Rajya Sabha', 'Fourth'),
    ('Scheduled Areas and Scheduled Tribes', 'Fifth'), ('Tribal areas of Assam, Meghalaya, Tripura and Mizoram', 'Sixth'),
    ('Union, State and Concurrent Lists', 'Seventh'), ('Languages', 'Eighth'), ('Anti-defection', 'Tenth'),
    ('Powers of panchayats', 'Eleventh'), ('Powers of municipalities', 'Twelfth'),
]
RIVERS = [
    ('Godavari', 'Trimbakeshwar, Nashik'), ('Krishna', 'Mahabaleshwar'), ('Kaveri', 'Talakaveri, Kodagu'),
    ('Narmada', 'Amarkantak'), ('Tapi', 'Multai, Betul'), ('Mahanadi', 'Sihawa, Chhattisgarh'),
    ('Ganga (Bhagirathi)', 'Gangotri glacier'), ('Yamuna', 'Yamunotri glacier'), ('Chambal', 'Janapav, near Mhow'),
]
PASSES = [
    ('Zoji La', 'Ladakh and Kashmir'), ('Nathu La', 'Sikkim'), ('Shipki La', 'Himachal Pradesh'),
    ('Rohtang Pass', 'Himachal Pradesh'), ('Khardung La', 'Ladakh'), ('Bomdi La', 'Arunachal Pradesh'),
    ('Lipulekh', 'Uttarakhand'), ('Jelep La', 'Sikkim'), ('Banihal Pass', 'Jammu and Kashmir'),
    ('Palghat Gap', 'Kerala–Tamil Nadu'), ('Bhor Ghat', 'Maharashtra'),
]
PARKS = [
    ('Jim Corbett National Park', 'Uttarakhand'), ('Kaziranga National Park', 'Assam'), ('Gir National Park', 'Gujarat'),
    ('Sundarbans National Park', 'West Bengal'), ('Bandipur National Park', 'Karnataka'), ('Periyar National Park', 'Kerala'),
    ('Ranthambore National Park', 'Rajasthan'), ('Kanha National Park', 'Madhya Pradesh'),
    ('Bandhavgarh National Park', 'Madhya Pradesh'), ('Silent Valley National Park', 'Kerala'),
    ('Keibul Lamjao National Park', 'Manipur'), ('Manas National Park', 'Assam'), ('Dudhwa National Park', 'Uttar Pradesh'),
    ('Valley of Flowers National Park', 'Uttarakhand'), ('Great Himalayan National Park', 'Himachal Pradesh'),
    ('Hemis National Park', 'Ladakh'), ('Simlipal National Park', 'Odisha'), ('Nagarhole National Park', 'Karnataka'),
    ('Tadoba National Park', 'Maharashtra'), ('Namdapha National Park', 'Arunachal Pradesh'),
    ('Eravikulam National Park', 'Kerala'), ('Mudumalai National Park', 'Tamil Nadu'), ('Desert National Park', 'Rajasthan'),
    ('Bhitarkanika National Park', 'Odisha'), ('Dachigam National Park', 'Jammu and Kashmir'),
    ('Khangchendzonga National Park', 'Sikkim'), ('Kuno National Park', 'Madhya Pradesh'),
    ('Rajaji National Park', 'Uttarakhand'), ('Nokrek National Park', 'Meghalaya'), ('Dibru-Saikhowa National Park', 'Assam'),
    ('Indravati National Park', 'Chhattisgarh'), ('Betla National Park', 'Jharkhand'), ('Valmiki National Park', 'Bihar'),
]
HERITAGE = [
    ('Taj Mahal', 'Uttar Pradesh'), ('Ajanta Caves', 'Maharashtra'), ('Ellora Caves', 'Maharashtra'),
    ('Konark Sun Temple', 'Odisha'), ('Khajuraho temples', 'Madhya Pradesh'), ('Hampi', 'Karnataka'),
    ('Mahabalipuram monuments', 'Tamil Nadu'), ('Qutb Minar', 'Delhi'), ('Red Fort', 'Delhi'),
    ('Humayun’s Tomb', 'Delhi'), ('Fatehpur Sikri', 'Uttar Pradesh'), ('Sanchi Stupa', 'Madhya Pradesh'),
    ('Bhimbetka rock shelters', 'Madhya Pradesh'), ('Elephanta Caves', 'Maharashtra'), ('Pattadakal', 'Karnataka'),
    ('Great Living Chola Temples', 'Tamil Nadu'), ('Champaner-Pavagadh', 'Gujarat'), ('Rani ki Vav', 'Gujarat'),
    ('Dholavira', 'Gujarat'), ('Ramappa Temple', 'Telangana'), ('Jantar Mantar, Jaipur', 'Rajasthan'),
    ('Mahabodhi Temple', 'Bihar'), ('Nalanda Mahavihara', 'Bihar'), ('Keoladeo National Park', 'Rajasthan'),
    ('Santiniketan', 'West Bengal'), ('Hoysala temples', 'Karnataka'), ('Churches and Convents of Goa', 'Goa'),
    ('Historic city of Ahmedabad', 'Gujarat'), ('Moidams of the Ahom dynasty', 'Assam'),
]
GOVERNORS = [
    ('Permanent Settlement of Bengal', 'Lord Cornwallis'), ('Subsidiary Alliance', 'Lord Wellesley'),
    ('Doctrine of Lapse', 'Lord Dalhousie'), ('Abolition of sati', 'Lord William Bentinck'),
    ('Vernacular Press Act', 'Lord Lytton'), ('Ilbert Bill', 'Lord Ripon'), ('Partition of Bengal', 'Lord Curzon'),
    ('Moving the capital to Delhi', 'Lord Hardinge II'), ('Rowlatt Act', 'Lord Chelmsford'),
    ('Simon Commission’s visit', 'Lord Irwin'), ('Quit India Movement', 'Lord Linlithgow'),
    ('June 3rd Plan for partition', 'Lord Mountbatten'), ('Resolution on local self-government', 'Lord Ripon'),
    ('Indian Universities Act, 1904', 'Lord Curzon'), ('Revolt of 1857', 'Lord Canning'),
]
YEARS = [
    ('Battle of Plassey', '1757'), ('Battle of Buxar', '1764'), ('Third Battle of Panipat', '1761'),
    ('First Battle of Panipat', '1526'), ('Second Battle of Panipat', '1556'), ('Battle of Khanwa', '1527'),
    ('Battle of Talikota', '1565'), ('Battle of Haldighati', '1576'), ('Revolt against the Company (Sepoy Mutiny)', '1857'),
    ('Founding of the Indian National Congress', '1885'), ('Partition of Bengal', '1905'), ('Founding of the Muslim League', '1906'),
    ('Morley-Minto Reforms', '1909'), ('Lucknow Pact', '1916'), ('Champaran Satyagraha', '1917'),
    ('Jallianwala Bagh massacre', '1919'), ('Chauri Chaura incident', '1922'), ('Dandi March', '1930'),
    ('Gandhi-Irwin Pact', '1931'), ('Poona Pact', '1932'), ('Government of India Act', '1935'),
    ('Quit India Movement', '1942'), ('Cabinet Mission', '1946'), ('Constitution coming into force', '1950'),
]
COMMITTEES = [
    ('Balwant Rai Mehta Committee', 'Three-tier Panchayati Raj'), ('Ashok Mehta Committee', 'Two-tier Panchayati Raj'),
    ('Sarkaria Commission', 'Centre–state relations'), ('Swaran Singh Committee', 'Fundamental Duties'),
    ('Kothari Commission', 'Education'), ('Narasimham Committee', 'Banking sector reform'),
    ('Rangarajan Committee', 'Measuring poverty'), ('Malhotra Committee', 'Insurance sector reform'),
    ('Vohra Committee', 'Criminalisation of politics'), ('Dinesh Goswami Committee', 'Electoral reforms'),
    ('Indrajit Gupta Committee', 'State funding of elections'), ('Punchhi Commission', 'Centre–state relations (second)'),
]
BOOKS = [
    ('Arthashastra', 'Kautilya'), ('Indica', 'Megasthenes'), ('Abhijnanashakuntalam', 'Kalidasa'),
    ('Mudrarakshasa', 'Vishakhadatta'), ('Harshacharita', 'Banabhatta'), ('Rajatarangini', 'Kalhana'),
    ('Gita Govinda', 'Jayadeva'), ('Ain-i-Akbari', 'Abul Fazl'), ('Baburnama', 'Babur'),
    ('Humayun-nama', 'Gulbadan Begum'), ('Prithviraj Raso', 'Chand Bardai'), ('Mrichchhakatika', 'Shudraka'),
    ('Natyashastra', 'Bharata Muni'), ('Panchatantra', 'Vishnu Sharma'), ('Ashtadhyayi', 'Panini'),
    ('Buddhacharita', 'Ashvaghosha'), ('Kitab-ul-Hind', 'Al-Biruni'), ('Rihla', 'Ibn Battuta'),
    ('Amuktamalyada', 'Krishnadevaraya'), ('Tirukkural', 'Thiruvalluvar'), ('Silappatikaram', 'Ilango Adigal'),
    ('Gitanjali', 'Rabindranath Tagore'), ('Anandamath', 'Bankim Chandra Chattopadhyay'), ('Hind Swaraj', 'Mahatma Gandhi'),
    ('The Discovery of India', 'Jawaharlal Nehru'), ('Annihilation of Caste', 'B. R. Ambedkar'), ('Gita Rahasya', 'Bal Gangadhar Tilak'),
    ('Poverty and Un-British Rule in India', 'Dadabhai Naoroji'),
]
MUSICIANS = [
    ('Bismillah Khan', 'Shehnai'), ('Ravi Shankar', 'Sitar'), ('Zakir Hussain', 'Tabla'), ('Amjad Ali Khan', 'Sarod'),
    ('Hariprasad Chaurasia', 'Flute'), ('Shivkumar Sharma', 'Santoor'), ('U. Srinivas', 'Mandolin'),
    ('L. Subramaniam', 'Violin'),
]


def pairs(r, subject, section, sub, rows, ask, why, level=2, reverse=None):
    """One question per row (and the reverse when it can't be ambiguous)."""
    out = []
    values = sorted({v for _, v in rows})
    for k, v in rows:
        wrong = [x for x in values if x != v]
        r.shuffle(wrong)
        out.append(item(subject, level, LABEL[section], ask.format(k=k, v=v), v, wrong, why.format(k=k, v=v), f'{section}:{sub}'))
    if reverse:
        by_v = {}
        for k, v in rows:
            by_v.setdefault(v, []).append(k)
        keys = [k for k, _ in rows]
        for v, ks in by_v.items():
            if len(ks) != 1:
                continue  # several answers fit; skip
            k = ks[0]
            wrong = [x for x in keys if x not in ks]
            r.shuffle(wrong)
            out.append(item(subject, level, LABEL[section], reverse.format(k=k, v=v), k, wrong, why.format(k=k, v=v), f'{section}:{sub}'))
    return out


def generate_neet():
    r = rng(51)
    out = []
    out += pairs(r, 'neet', 'zoology', 'health', PATHOGENS, 'Which organism causes {k}?', '{k} is caused by {v}.',
                 reverse='{v} causes which disease?')
    out += pairs(r, 'neet', 'zoology', 'health', VECTORS, 'Which vector spreads {k}?', '{k} is spread by the {v}.',
                 reverse='The {v} spreads which disease?')
    out += pairs(r, 'neet', 'zoology', 'nutrition', VITAMINS, 'Lack of {k} causes which condition?', 'Lack of {k} causes {v}.', 1,
                 reverse='{v} is caused by a lack of which vitamin?')
    out += pairs(r, 'neet', 'zoology', 'hormones', HORMONES, 'Where is {k} made?', '{k} comes from the {v}.',
                 reverse='Which hormone is made by the {v}?')
    out += pairs(r, 'neet', 'botany', 'cell', ORGANELLES, 'What is the main job of the {k}?', 'The {k}: {v}.', 1,
                 reverse='Which organelle is responsible for: {v}?')
    out += pairs(r, 'neet', 'zoology', 'animal kingdom', PHYLA, 'Which phylum does {k} belong to?', '{k} belongs to {v}.')
    out += pairs(r, 'neet', 'zoology', 'animal kingdom', CLASSES, 'Which class does {k} belong to?', '{k} belongs to class {v}.')
    out += pairs(r, 'neet', 'botany', 'morphology', FAMILIES, 'Which family does {k} belong to?', '{k} belongs to {v}.', 1)
    out += pairs(r, 'neet', 'botany', 'scientists', SCIENTISTS, 'What is {k} known for?', '{k}: {v}.',
                 reverse='Who is known for this: {v}?')
    return dedupe(out)


def generate_upsc():
    r = rng(61)
    out = []
    out += pairs(r, 'upsc', 'geography', 'states', CAPITALS, 'What is the capital of {k}?', 'The capital of {k} is {v}.', 1,
                 reverse='{v} is the capital of which state?')
    out += pairs(r, 'upsc', 'economy', 'international bodies', HQ, 'Where is the headquarters of the {k}?', 'The {k} is based in {v}.')
    out += pairs(r, 'upsc', 'culture', 'dance', DANCES, '{k} is a dance form of which state?', '{k} comes from {v}.')
    out += pairs(r, 'upsc', 'culture', 'painting', PAINTINGS, 'Which state is {k} painting from?', '{k} painting comes from {v}.',
                 reverse='Which painting style comes from {v}?')
    out += pairs(r, 'upsc', 'culture', 'festivals', FESTIVALS, '{k} is mainly celebrated in which state or UT?', '{k} is a festival of {v}.')
    out += pairs(r, 'upsc', 'polity', 'articles', ARTICLES, 'Which Article of the Constitution deals with this: {k}?',
                 'Article {v}: {k}.', 3, reverse='What does Article {v} deal with?')
    out += pairs(r, 'upsc', 'polity', 'schedules', SCHEDULES, 'Which Schedule of the Constitution covers this: {k}?',
                 'The {v} Schedule covers {k}.', 2, reverse='What does the {v} Schedule cover?')
    out += pairs(r, 'upsc', 'geography', 'rivers', RIVERS, 'Where does the {k} river rise?', 'The {k} rises at {v}.',
                 reverse='Which river rises at {v}?')
    out += pairs(r, 'upsc', 'geography', 'passes', PASSES, 'Where is {k}?', '{k} is in {v}.')
    out += pairs(r, 'upsc', 'environment', 'protected areas', PARKS, 'Which state or UT is {k} in?', '{k} is in {v}.')
    out += pairs(r, 'upsc', 'culture', 'heritage', HERITAGE, 'Which state or UT is the World Heritage Site “{k}” in?', '{k} is in {v}.')
    out += pairs(r, 'upsc', 'history', 'governors-general', GOVERNORS, 'Under which Governor-General or Viceroy did this happen: {k}?',
                 '{k}: {v}.', 2)
    out += pairs(r, 'upsc', 'history', 'dates', YEARS, 'In which year did this happen: {k}?', '{k}: {v}.', 2,
                 reverse='Which event took place in {v}?')
    out += pairs(r, 'upsc', 'polity', 'committees', COMMITTEES, 'What was the {k} about?', '{k}: {v}.', 3,
                 reverse='Which committee or commission dealt with this: {v}?')
    out += pairs(r, 'upsc', 'culture', 'literature', BOOKS, 'Who wrote “{k}”?', '“{k}” was written by {v}.',
                 reverse='Which work did {v} write?')
    out += pairs(r, 'upsc', 'culture', 'music', MUSICIANS, 'Which instrument is {k} known for?', '{k}: {v}.', 1,
                 reverse='Who is famous for the {v}?')
    return dedupe(out)


if __name__ == '__main__':
    from common import write
    print('neet facts', write('neet_facts', generate_neet()))
    print('upsc facts', write('upsc_facts', generate_upsc()))
