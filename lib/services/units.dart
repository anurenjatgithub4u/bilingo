/// Units on the learning path: every [kUnitDays] days share a theme, a goal
/// the learner can name ("Order food"), a grammar tip and a short set of
/// everyday phrases practised in a lesson of their own.
///
/// Phrase meanings follow the word list's style: a romanisation in brackets
/// first for scripts other than Latin. Before release, a native speaker
/// should review each language.
library;

const kUnitDays = 5;

class Phrase {
  const Phrase(this.text, this.meaning);

  /// In the language being learned.
  final String text;

  /// In English; "(romanisation) meaning" for other scripts.
  final String meaning;
}

class GrammarTip {
  const GrammarTip(this.title, this.body, [this.examples = const []]);

  final String title;

  /// Short paragraphs.
  final List<String> body;

  /// (example, what it means).
  final List<(String, String)> examples;
}

class Unit {
  const Unit({
    required this.title,
    required this.goal,
    required this.tip,
    required this.phrases,
  });

  /// "Greetings".
  final String title;

  /// What the learner can do after it: "Greet people and say goodbye".
  final String goal;
  final GrammarTip tip;
  final List<Phrase> phrases;
}

/// The units of [lang], in path order; empty when none are written yet.
List<Unit> unitsFor(String lang) => kUnits[lang] ?? const [];

/// The unit day [day] (from 1) belongs to, as an index into [unitsFor];
/// null past the written units.
int? unitIndexForDay(String lang, int day) {
  if (day < 1) return null;
  final i = (day - 1) ~/ kUnitDays;
  return i < unitsFor(lang).length ? i : null;
}

/// Whether [day] opens a unit.
bool startsUnit(String lang, int day) =>
    unitIndexForDay(lang, day) != null && (day - 1) % kUnitDays == 0;

const kUnits = <String, List<Unit>>{
  'en': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'Friendly or formal?',
        [
          '"Hi" and "See you" are for friends and family. "Hello", '
              '"Good morning" and "Goodbye" fit anywhere, at work too.',
          'Morning is until about noon, afternoon until about six, and evening '
              'after that. "Good night" is only for when you leave or go to '
              'bed, never as a greeting.',
        ],
        [
          ('Good evening, sir.', 'A polite greeting after six'),
          ('Hi Ravi, how are you?', 'A friendly greeting'),
        ],
      ),
      phrases: [
        Phrase('Good morning', 'A greeting before noon.'),
        Phrase('How are you?', 'Asking how someone is.'),
        Phrase("I'm fine, thank you", 'A polite reply to "How are you?".'),
        Phrase('Nice to meet you', 'Said when you meet someone new.'),
        Phrase('See you later', 'A friendly goodbye.'),
        Phrase('Have a nice day', 'A kind wish when you leave.'),
      ],
    ),
    Unit(
      title: 'About you',
      goal: 'Introduce yourself',
      tip: GrammarTip(
        'I am, you are, he is',
        [
          'The verb "be" changes with the person: I am, you are, he is, she '
              'is, it is, we are, they are.',
          'In speech it is usually short: I\'m, you\'re, he\'s, we\'re, '
              'they\'re.',
        ],
        [
          ("I'm a student.", 'I am a student'),
          ("She's from Delhi.", 'She is from Delhi'),
        ],
      ),
      phrases: [
        Phrase('My name is Sara', 'Telling someone your name.'),
        Phrase("I'm from India", 'Saying where you come from.'),
        Phrase('I live in a small town', 'Saying where your home is.'),
        Phrase('I work as a teacher', 'Saying what your job is.'),
        Phrase("I'm learning English", 'Saying what you are studying now.'),
        Phrase('What do you do?', 'Asking about someone\'s job.'),
      ],
    ),
    Unit(
      title: 'Polite requests',
      goal: 'Ask for things politely',
      tip: GrammarTip(
        'Can I… and Could you…?',
        [
          '"Can I…?" asks for something for yourself. "Could you…?" asks '
              'someone else to do something, and sounds a little more polite.',
          'Adding "please" at the end makes any request softer.',
        ],
        [
          ('Can I sit here?', 'Asking permission'),
          ('Could you open the window, please?', 'Asking someone to help'),
        ],
      ),
      phrases: [
        Phrase('Can I have some water?', 'Asking for water.'),
        Phrase('Could you help me, please?', 'Asking someone for help.'),
        Phrase('Excuse me', 'Getting attention, or getting past someone.'),
        Phrase("Sorry, I don't understand", 'Saying you did not follow.'),
        Phrase('Could you say that again?', 'Asking someone to repeat.'),
        Phrase('Thank you so much', 'A warm thank you.'),
      ],
    ),
    Unit(
      title: 'Food and drink',
      goal: 'Order in a café or restaurant',
      tip: GrammarTip(
        'A, an and some',
        [
          'Use "a" before a consonant sound and "an" before a vowel sound: '
              'a cup, an orange, an hour.',
          'Use "some" for things you do not count: some water, some rice.',
        ],
        [('An apple and a banana, please.', ''), ('Can I have some tea?', '')],
      ),
      phrases: [
        Phrase('I would like a cup of tea', 'Ordering politely.'),
        Phrase('Can I see the menu?', 'Asking for the list of dishes.'),
        Phrase('Is it spicy?', 'Asking how hot the food is.'),
        Phrase("I'm vegetarian", 'Saying you do not eat meat.'),
        Phrase('It was delicious', 'Saying you enjoyed the food.'),
        Phrase('The bill, please', 'Asking to pay.'),
      ],
    ),
    Unit(
      title: 'Getting around',
      goal: 'Ask for and follow directions',
      tip: GrammarTip(
        'In, on, at, next to',
        [
          '"In" is for inside an area (in the city), "on" for a street or '
              'surface (on MG Road), "at" for an exact place (at the station).',
          '"Next to" means beside: the bank is next to the post office.',
        ],
        [('The shop is on the left.', ''), ("I'll wait at the gate.", '')],
      ),
      phrases: [
        Phrase('Where is the bus stop?', 'Asking where to catch a bus.'),
        Phrase('Turn left', 'A direction: go to the left.'),
        Phrase('Go straight', 'A direction: do not turn.'),
        Phrase('It is next to the bank', 'Saying where something is.'),
        Phrase('How far is it?', 'Asking about the distance.'),
        Phrase('Is this the right way?', 'Checking your route.'),
      ],
    ),
    Unit(
      title: 'Your day',
      goal: 'Talk about your daily routine',
      tip: GrammarTip(
        'He goes, she works',
        [
          'For habits, use the simple present. With he, she and it, add -s: '
              'I work, she works; I go, he goes.',
          'Words like usually, always and never come before the verb: I '
              'usually walk to work.',
        ],
        [('She wakes up at six.', ''), ('We never eat late.', '')],
      ),
      phrases: [
        Phrase('I wake up at six', 'Saying when your day starts.'),
        Phrase('She goes to work by bus', 'Saying how someone travels.'),
        Phrase('I usually have tea in the morning', 'A morning habit.'),
        Phrase('We eat dinner at eight', 'Saying when you have dinner.'),
        Phrase('He plays cricket on Sundays', 'A weekend habit.'),
        Phrase('What time do you finish work?', 'Asking about someone\'s day.'),
      ],
    ),
  ],
  'de': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'du or Sie?',
        [
          '"du" is for friends, family and children. "Sie" (always with a '
              'capital S) is the polite "you" for strangers, shops and work.',
          'When unsure, use Sie. People will offer du when they want it.',
        ],
        [
          ('Wie geht es Ihnen?', 'How are you? (polite)'),
          ("Wie geht's dir?", 'How are you? (friendly)'),
        ],
      ),
      phrases: [
        Phrase('Hallo', 'Hello.'),
        Phrase('Guten Morgen', 'Good morning.'),
        Phrase("Wie geht's?", 'How are you? (informal)'),
        Phrase("Mir geht's gut, danke", "I'm fine, thanks."),
        Phrase('Tschüss', 'Bye. (informal)'),
        Phrase('Auf Wiedersehen', 'Goodbye. (formal)'),
      ],
    ),
    Unit(
      title: 'About you',
      goal: 'Introduce yourself',
      tip: GrammarTip(
        'ich lerne, du lernst',
        [
          'Verbs change their ending with the person: ich lerne, du lernst, '
              'er/sie lernt, wir lernen.',
          'In a statement the verb always comes second: Ich wohne in Berlin. '
              'In Berlin wohne ich.',
        ],
        [
          ('Ich heiße Anna.', 'My name is Anna'),
          ('Woher kommst du?', 'Where are you from?'),
        ],
      ),
      phrases: [
        Phrase('Ich heiße Anna', 'My name is Anna.'),
        Phrase('Ich komme aus Indien', 'I come from India.'),
        Phrase('Ich wohne in Berlin', 'I live in Berlin.'),
        Phrase('Ich lerne Deutsch', 'I am learning German.'),
        Phrase('Wie heißt du?', "What's your name?"),
        Phrase('Woher kommst du?', 'Where are you from?'),
      ],
    ),
    Unit(
      title: 'Polite requests',
      goal: 'Ask for things politely',
      tip: GrammarTip(
        'Bitte does many jobs',
        [
          '"Bitte" means please, but also "you\'re welcome" after Danke, and '
              '"pardon?" when you did not hear.',
          '"Entschuldigung" gets attention or says sorry.',
        ],
        [
          ('Danke! – Bitte!', 'Thanks! – You\'re welcome!'),
          ('Bitte?', 'Pardon?'),
        ],
      ),
      phrases: [
        Phrase('Bitte', "Please. Also: you're welcome."),
        Phrase('Danke schön', 'Thank you very much.'),
        Phrase('Entschuldigung', 'Excuse me. / Sorry.'),
        Phrase('Ich verstehe nicht', "I don't understand."),
        Phrase('Können Sie das wiederholen?', 'Can you repeat that?'),
        Phrase('Sprechen Sie Englisch?', 'Do you speak English?'),
      ],
    ),
    Unit(
      title: 'Food and drink',
      goal: 'Order in a café or restaurant',
      tip: GrammarTip(
        'der, die, das',
        [
          'Every German noun has a gender: der (masculine), die (feminine) or '
              'das (neuter). Learn each noun with its article.',
          'After "Ich möchte", der becomes den and ein becomes einen: der '
              'Kaffee → Ich möchte einen Kaffee.',
        ],
        [
          ('der Tee, die Suppe, das Wasser', 'the tea, the soup, the water'),
          ('Ich möchte einen Tee.', "I'd like a tea"),
        ],
      ),
      phrases: [
        Phrase('Ich möchte einen Kaffee', "I'd like a coffee."),
        Phrase('Was empfehlen Sie?', 'What do you recommend?'),
        Phrase(
          'Ich bin Vegetarier',
          "I'm vegetarian. (a woman says Vegetarierin)",
        ),
        Phrase('Das schmeckt gut', 'That tastes good.'),
        Phrase('Noch ein Wasser, bitte', 'Another water, please.'),
        Phrase('Die Rechnung, bitte', 'The bill, please.'),
      ],
    ),
    Unit(
      title: 'Getting around',
      goal: 'Ask for and follow directions',
      tip: GrammarTip(
        'Nouns start with a capital',
        [
          'Every German noun is written with a capital letter, wherever it is '
              'in the sentence: der Bahnhof, eine Apotheke.',
          'It helps you spot the nouns when you read.',
        ],
        [('Wo ist der Bahnhof?', 'Where is the station?')],
      ),
      phrases: [
        Phrase('Wo ist der Bahnhof?', 'Where is the train station?'),
        Phrase('Links', 'Left.'),
        Phrase('Rechts', 'Right.'),
        Phrase('Geradeaus', 'Straight ahead.'),
        Phrase('Wie weit ist es?', 'How far is it?'),
        Phrase('Ich suche eine Apotheke', "I'm looking for a pharmacy."),
      ],
    ),
    Unit(
      title: 'Your day',
      goal: 'Talk about your daily routine',
      tip: GrammarTip(
        'Verbs that split: aufstehen',
        [
          'Some verbs split in two: aufstehen (to get up) becomes "Ich stehe '
              'um sieben Uhr auf". The small part goes to the end.',
          'Starting with a time pushes the subject after the verb: Am Abend '
              'koche ich.',
        ],
        [
          ('Ich stehe früh auf.', 'I get up early'),
          ('Am Abend koche ich.', 'In the evening I cook'),
        ],
      ),
      phrases: [
        Phrase('Ich stehe um sieben Uhr auf', 'I get up at seven o\'clock.'),
        Phrase('Ich arbeite von neun bis fünf', 'I work from nine to five.'),
        Phrase('Am Abend koche ich', 'In the evening I cook.'),
        Phrase('Wir essen um acht', 'We eat at eight.'),
        Phrase('Am Wochenende schlafe ich lange', 'At the weekend I sleep in.'),
        Phrase('Wann hast du Zeit?', 'When are you free?'),
      ],
    ),
  ],
  'fr': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'tu or vous?',
        [
          '"tu" is for friends, family and children. "vous" is the polite '
              '"you" for strangers and at work, and also "you" for several '
              'people.',
          'In shops, always start with "Bonjour" before asking anything.',
        ],
        [
          ('Comment allez-vous ?', 'How are you? (polite)'),
          ('Ça va ?', 'How are you? (friendly)'),
        ],
      ),
      phrases: [
        Phrase('Bonjour', 'Hello. / Good morning.'),
        Phrase('Bonsoir', 'Good evening.'),
        Phrase('Comment ça va ?', 'How are you?'),
        Phrase('Ça va bien, merci', "I'm fine, thanks."),
        Phrase('Au revoir', 'Goodbye.'),
        Phrase('À bientôt', 'See you soon.'),
      ],
    ),
    Unit(
      title: 'About you',
      goal: 'Introduce yourself',
      tip: GrammarTip(
        "je becomes j'",
        [
          'Before a vowel or a silent h, je, le, la and de lose their vowel: '
              "j'habite, l'eau, d'Inde.",
          'It makes French flow when spoken.',
        ],
        [
          ("J'apprends le français.", "I'm learning French"),
          ("Je viens d'Inde.", 'I come from India'),
        ],
      ),
      phrases: [
        Phrase("Je m'appelle Marie", 'My name is Marie.'),
        Phrase("Je viens d'Inde", 'I come from India.'),
        Phrase("J'habite à Paris", 'I live in Paris.'),
        Phrase("J'apprends le français", "I'm learning French."),
        Phrase("Comment tu t'appelles ?", "What's your name?"),
        Phrase("Tu viens d'où ?", 'Where are you from?'),
      ],
    ),
    Unit(
      title: 'Polite requests',
      goal: 'Ask for things politely',
      tip: GrammarTip(
        'ne … pas',
        [
          'To say "not", put ne before the verb and pas after it: Je ne '
              'comprends pas.',
          "Before a vowel, ne becomes n': Je n'aime pas.",
        ],
        [('Je ne parle pas allemand.', "I don't speak German")],
      ),
      phrases: [
        Phrase("S'il vous plaît", 'Please. (polite)'),
        Phrase('Merci beaucoup', 'Thank you very much.'),
        Phrase('Excusez-moi', 'Excuse me.'),
        Phrase('Je ne comprends pas', "I don't understand."),
        Phrase('Pouvez-vous répéter ?', 'Can you repeat?'),
        Phrase('Parlez-vous anglais ?', 'Do you speak English?'),
      ],
    ),
    Unit(
      title: 'Food and drink',
      goal: 'Order in a café or restaurant',
      tip: GrammarTip(
        'un or une, le or la',
        [
          'French nouns are masculine (un, le) or feminine (une, la): un café, '
              'une table, le thé, la soupe.',
          'Learn each noun with its article.',
        ],
        [('un croissant, une baguette', 'a croissant, a baguette')],
      ),
      phrases: [
        Phrase('Je voudrais un café', 'I would like a coffee.'),
        Phrase("Qu'est-ce que vous recommandez ?", 'What do you recommend?'),
        Phrase(
          'Je suis végétarien',
          "I'm vegetarian. (a woman says végétarienne)",
        ),
        Phrase("C'est délicieux", "It's delicious."),
        Phrase("Encore de l'eau, s'il vous plaît", 'More water, please.'),
        Phrase("L'addition, s'il vous plaît", 'The bill, please.'),
      ],
    ),
    Unit(
      title: 'Getting around',
      goal: 'Ask for and follow directions',
      tip: GrammarTip(
        'à + le = au',
        [
          'à and le join into au, à and les into aux: au restaurant, aux '
              'toilettes. With la nothing changes: à la gare.',
        ],
        [
          ('Je vais au marché.', "I'm going to the market"),
          ('Je vais à la gare.', "I'm going to the station"),
        ],
      ),
      phrases: [
        Phrase('Où est la gare ?', 'Where is the train station?'),
        Phrase('À gauche', 'On the left.'),
        Phrase('À droite', 'On the right.'),
        Phrase('Tout droit', 'Straight ahead.'),
        Phrase("C'est loin ?", 'Is it far?'),
        Phrase('Je cherche une pharmacie', "I'm looking for a pharmacy."),
      ],
    ),
    Unit(
      title: 'Your day',
      goal: 'Talk about your daily routine',
      tip: GrammarTip(
        'Verbs with me, te, se',
        [
          'Some verbs describe what you do to yourself and take me, te, se: '
              'se lever (to get up) → je me lève, tu te lèves, il se lève.',
        ],
        [('Je me lève tôt.', 'I get up early')],
      ),
      phrases: [
        Phrase('Je me lève à sept heures', 'I get up at seven.'),
        Phrase(
          'Je travaille de neuf heures à cinq heures',
          'I work from nine to five.',
        ),
        Phrase('Le soir, je fais la cuisine', 'In the evening I cook.'),
        Phrase('Nous dînons à huit heures', 'We have dinner at eight.'),
        Phrase(
          'Le week-end, je fais la grasse matinée',
          'At the weekend I sleep in.',
        ),
        Phrase('Tu es libre quand ?', 'When are you free?'),
      ],
    ),
  ],
  'es': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'tú or usted?',
        [
          '"tú" is for friends, family and people your age. "usted" is the '
              'polite "you" for older people and formal situations.',
          'In much of Spain tú is used widely; in Latin America usted is more '
              'common with strangers.',
        ],
        [
          ('¿Cómo está usted?', 'How are you? (polite)'),
          ('¿Cómo estás?', 'How are you? (friendly)'),
        ],
      ),
      phrases: [
        Phrase('Hola', 'Hello.'),
        Phrase('Buenos días', 'Good morning.'),
        Phrase('¿Qué tal?', "How's it going?"),
        Phrase('Muy bien, gracias', 'Very well, thanks.'),
        Phrase('Adiós', 'Goodbye.'),
        Phrase('Hasta luego', 'See you later.'),
      ],
    ),
    Unit(
      title: 'About you',
      goal: 'Introduce yourself',
      tip: GrammarTip(
        '¿ and ¡ at the start',
        [
          'Spanish questions and exclamations open with an upside-down mark: '
              '¿Cómo te llamas? ¡Hola!',
          'It shows from the start how to read the sentence aloud.',
        ],
        [('¿De dónde eres?', 'Where are you from?')],
      ),
      phrases: [
        Phrase('Me llamo Lucía', 'My name is Lucía.'),
        Phrase('Soy de la India', "I'm from India."),
        Phrase('Vivo en Madrid', 'I live in Madrid.'),
        Phrase('Estoy aprendiendo español', "I'm learning Spanish."),
        Phrase('¿Cómo te llamas?', "What's your name?"),
        Phrase('¿De dónde eres?', 'Where are you from?'),
      ],
    ),
    Unit(
      title: 'Polite requests',
      goal: 'Ask for things politely',
      tip: GrammarTip(
        'No before the verb',
        [
          'To say "not", put no right before the verb: No entiendo. No hablo '
              'alemán.',
        ],
        [('No tengo tiempo.', "I don't have time")],
      ),
      phrases: [
        Phrase('Por favor', 'Please.'),
        Phrase('Muchas gracias', 'Thank you very much.'),
        Phrase('Perdón', 'Sorry. / Excuse me.'),
        Phrase('No entiendo', "I don't understand."),
        Phrase('¿Puede repetir, por favor?', 'Can you repeat, please?'),
        Phrase('¿Habla inglés?', 'Do you speak English?'),
      ],
    ),
    Unit(
      title: 'Food and drink',
      goal: 'Order in a café or restaurant',
      tip: GrammarTip(
        'el or la, un or una',
        [
          'Spanish nouns are masculine (el, un) or feminine (la, una). Many '
              'masculine nouns end in -o and feminine ones in -a: el vaso, la '
              'mesa.',
        ],
        [('un café y una tostada', 'a coffee and a toast')],
      ),
      phrases: [
        Phrase('Quisiera un café', "I'd like a coffee."),
        Phrase('¿Qué me recomienda?', 'What do you recommend?'),
        Phrase('Soy vegetariano', "I'm vegetarian. (a woman says vegetariana)"),
        Phrase('Está delicioso', "It's delicious."),
        Phrase('Más agua, por favor', 'More water, please.'),
        Phrase('La cuenta, por favor', 'The bill, please.'),
      ],
    ),
    Unit(
      title: 'Getting around',
      goal: 'Ask for and follow directions',
      tip: GrammarTip(
        'ser and estar',
        [
          'Both mean "to be". estar is for where something is and how it is '
              'now: ¿Dónde está la estación? Estoy cansado.',
          'ser is for what something is: Soy profesor. Es grande.',
        ],
        [('El banco está aquí.', 'The bank is here')],
      ),
      phrases: [
        Phrase('¿Dónde está la estación?', 'Where is the station?'),
        Phrase('A la izquierda', 'On the left.'),
        Phrase('A la derecha', 'On the right.'),
        Phrase('Todo recto', 'Straight ahead.'),
        Phrase('¿Está lejos?', 'Is it far?'),
        Phrase('Busco una farmacia', "I'm looking for a pharmacy."),
      ],
    ),
    Unit(
      title: 'Your day',
      goal: 'Talk about your daily routine',
      tip: GrammarTip(
        'me levanto, te levantas',
        [
          'Verbs like levantarse (to get up) take me, te, se before them: me '
              'levanto, te levantas, se levanta.',
        ],
        [('Me levanto a las siete.', 'I get up at seven')],
      ),
      phrases: [
        Phrase('Me levanto a las siete', 'I get up at seven.'),
        Phrase('Trabajo de nueve a cinco', 'I work from nine to five.'),
        Phrase('Por la noche cocino', 'In the evening I cook.'),
        Phrase('Cenamos a las ocho', 'We have dinner at eight.'),
        Phrase(
          'Los fines de semana duermo mucho',
          'At weekends I sleep a lot.',
        ),
        Phrase('¿Cuándo estás libre?', 'When are you free?'),
      ],
    ),
  ],
  'hi': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'आप or तुम?',
        [
          'आप (aap) is the respectful "you" for elders, strangers and at work. '
              'तुम (tum) is for friends and family.',
          'With आप the verb ends in -ए or हैं: आप कैसे हैं? (aap kaise hain?)',
        ],
        [
          ('आप कैसे हैं?', '(aap kaise hain?) How are you? (respectful)'),
          ('तुम कैसे हो?', '(tum kaise ho?) How are you? (friendly)'),
        ],
      ),
      phrases: [
        Phrase('नमस्ते', '(namaste) Hello. / Goodbye.'),
        Phrase('आप कैसे हैं?', '(aap kaise hain?) How are you?'),
        Phrase('मैं ठीक हूँ', '(main theek hoon) I am fine.'),
        Phrase('धन्यवाद', '(dhanyavaad) Thank you.'),
        Phrase('आपका नाम क्या है?', '(aapka naam kya hai?) What is your name?'),
        Phrase('फिर मिलेंगे', '(phir milenge) See you again.'),
      ],
    ),
    Unit(
      title: 'Everyday needs',
      goal: 'Ask for what you need',
      tip: GrammarTip(
        'The verb comes last',
        [
          'Hindi sentences end with the verb: मुझे पानी चाहिए (mujhe paani '
              'chahiye), literally "to me water is needed".',
          'Small words like में (in), पर (on) and का/की/के (of) come after the '
              'noun: घर में (ghar mein), in the house.',
        ],
        [('मैं घर में हूँ।', '(main ghar mein hoon) I am at home')],
      ),
      phrases: [
        Phrase('मुझे पानी चाहिए', '(mujhe paani chahiye) I need water.'),
        Phrase('यह कितने का है?', '(yah kitne ka hai?) How much is this?'),
        Phrase(
          'मुझे समझ नहीं आया',
          "(mujhe samajh nahin aaya) I didn't understand.",
        ),
        Phrase('धीरे बोलिए', '(dheere boliye) Please speak slowly.'),
        Phrase('यह कहाँ है?', '(yah kahaan hai?) Where is this?'),
        Phrase('बहुत अच्छा', '(bahut achchha) Very good.'),
      ],
    ),
  ],
  'ja': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say thank you',
      tip: GrammarTip(
        'Polite by default',
        [
          'Japanese has polite and casual forms. Learners should start with '
              'the polite ones, which end in です (desu) or ます (masu).',
          'ございます (gozaimasu) makes a greeting or thanks more polite.',
        ],
        [
          ('ありがとう', '(arigatou) Thanks (casual)'),
          ('ありがとうございます', '(arigatou gozaimasu) Thank you (polite)'),
        ],
      ),
      phrases: [
        Phrase('こんにちは', '(konnichiwa) Hello.'),
        Phrase('おはようございます', '(ohayou gozaimasu) Good morning.'),
        Phrase('はじめまして', '(hajimemashite) Nice to meet you.'),
        Phrase('ありがとうございます', '(arigatou gozaimasu) Thank you.'),
        Phrase('すみません', '(sumimasen) Excuse me. / Sorry.'),
        Phrase('さようなら', '(sayounara) Goodbye.'),
      ],
    ),
    Unit(
      title: 'Getting help',
      goal: 'Ask simple questions',
      tip: GrammarTip(
        'か makes a question',
        [
          'Add か (ka) to the end of a sentence to make it a question: '
              'これは水です (kore wa mizu desu, this is water) → これは水ですか.',
          'は (written ha, said wa) marks what you are talking about.',
        ],
        [('駅はどこですか', '(eki wa doko desu ka) Where is the station?')],
      ),
      phrases: [
        Phrase('わかりません', "(wakarimasen) I don't understand."),
        Phrase('これはいくらですか', '(kore wa ikura desu ka) How much is this?'),
        Phrase('駅はどこですか', '(eki wa doko desu ka) Where is the station?'),
        Phrase('水をください', '(mizu o kudasai) Water, please.'),
        Phrase('お願いします', '(onegaishimasu) Please.'),
        Phrase('もう一度お願いします', '(mou ichido onegaishimasu) Once more, please.'),
      ],
    ),
  ],
  'ko': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'Two ways to say goodbye',
        [
          '안녕히 가세요 (annyeonghi gaseyo) is said to someone who is leaving. '
              '안녕히 계세요 (annyeonghi gyeseyo) is said by the one leaving, to '
              'someone who stays.',
        ],
        [('안녕히 계세요', '(annyeonghi gyeseyo) Goodbye (you leave, they stay)')],
      ),
      phrases: [
        Phrase('안녕하세요', '(annyeonghaseyo) Hello.'),
        Phrase('감사합니다', '(gamsahamnida) Thank you.'),
        Phrase('네', '(ne) Yes.'),
        Phrase('아니요', '(aniyo) No.'),
        Phrase('만나서 반갑습니다', '(mannaseo bangapseumnida) Nice to meet you.'),
        Phrase('안녕히 가세요', '(annyeonghi gaseyo) Goodbye. (to someone leaving)'),
      ],
    ),
    Unit(
      title: 'Getting help',
      goal: 'Ask for things and prices',
      tip: GrammarTip(
        '주세요 for requests',
        [
          '주세요 (juseyo) after a noun means "please give me": 물 주세요 '
              '(mul juseyo), water, please.',
        ],
        [('커피 주세요', '(keopi juseyo) Coffee, please')],
      ),
      phrases: [
        Phrase('이거 얼마예요?', '(igeo eolmayeyo?) How much is this?'),
        Phrase('화장실이 어디예요?', '(hwajangsiri eodiyeyo?) Where is the toilet?'),
        Phrase('물 주세요', '(mul juseyo) Water, please.'),
        Phrase('잘 모르겠어요', "(jal moreugesseoyo) I don't really know."),
        Phrase('다시 말해 주세요', '(dasi malhae juseyo) Please say it again.'),
        Phrase('맛있어요', "(masisseoyo) It's delicious."),
      ],
    ),
  ],
  'ar': [
    Unit(
      title: 'Greetings',
      goal: 'Greet people and say goodbye',
      tip: GrammarTip(
        'Read from right to left',
        [
          'Arabic is written from right to left, and most letters join to the '
              'next one.',
          'السلام عليكم (as-salaamu alaykum) is answered with وعليكم السلام (wa '
              'alaykum as-salaam).',
        ],
        [('السلام عليكم', '(as-salaamu alaykum) Peace be upon you')],
      ),
      phrases: [
        Phrase('مرحبا', '(marhaban) Hello.'),
        Phrase('السلام عليكم', '(as-salaamu alaykum) Peace be upon you.'),
        Phrase('وعليكم السلام', '(wa alaykum as-salaam) And upon you peace.'),
        Phrase('كيف حالك؟', '(kayfa haaluk?) How are you?'),
        Phrase('شكرا', '(shukran) Thank you.'),
        Phrase('مع السلامة', "(ma'a as-salaama) Goodbye."),
      ],
    ),
    Unit(
      title: 'Getting help',
      goal: 'Ask for what you need',
      tip: GrammarTip(
        'No "is" in the present',
        [
          'In the present tense Arabic leaves out "is": البيت كبير (al-bayt '
              'kabeer) means "the house is big", word for word "the house big".',
        ],
        [('الماء بارد', '(al-maa barid) The water is cold')],
      ),
      phrases: [
        Phrase('من فضلك', '(min fadlak) Please.'),
        Phrase('لا أفهم', "(laa afham) I don't understand."),
        Phrase('كم السعر؟', "(kam as-si'r?) What is the price?"),
        Phrase('أين الحمام؟', '(ayna al-hammaam?) Where is the bathroom?'),
        Phrase('نعم', "(na'am) Yes."),
        Phrase('لا', '(laa) No.'),
      ],
    ),
  ],
};
