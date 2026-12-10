"""Word lists, numbers and everyday phrases for the languages added in 1.9:
French, Spanish, Hindi, Japanese, Korean and Arabic.

Each WORDS block is one word per line: word | romanisation | meaning | level | topic.
Romanisation is empty for Latin-script languages. Level: 1 beginner, 2 intermediate,
3 advanced (or a culture word with no one-word English match).

Hindi words already live in android/app/src/main/assets/words.json; only its
numbers and phrases are here. The add_words() helper merges the rest into words.json.

Native-speaker review before release is recommended, especially for ja, ko and ar.
"""

NAMES = {'fr': 'French', 'es': 'Spanish', 'hi': 'Hindi', 'ja': 'Japanese', 'ko': 'Korean', 'ar': 'Arabic'}

WORDS = {
'fr': """
bonjour||Hello; good morning|1|greetings
merci||Thank you|1|greetings
au revoir||Goodbye|1|greetings
oui||Yes|1|basics
non||No|1|basics
s'il vous plaît||Please (polite)|1|greetings
l'eau||Water|1|food
le pain||Bread|1|food
le fromage||Cheese|1|food
la pomme||Apple|1|food
le lait||Milk|1|food
le café||Coffee|1|food
la maison||House; home|1|home
la famille||Family|1|family
la mère||Mother|1|family
le père||Father|1|family
le frère||Brother|1|family
la sœur||Sister|1|family
l'ami||Friend|1|people
le chat||Cat|1|nature
le chien||Dog|1|nature
le livre||Book|1|school
l'école||School|1|school
le jour||Day|1|time
la nuit||Night|1|time
aujourd'hui||Today|1|time
demain||Tomorrow|1|time
hier||Yesterday|1|time
grand||Big; tall|1|adjectives
petit||Small|1|adjectives
bon||Good|1|adjectives
rouge||Red|1|colours
bleu||Blue|1|colours
vert||Green|1|colours
manger||To eat|1|verbs
boire||To drink|1|verbs
aller||To go|1|verbs
le voyage||Trip; journey|2|travel
la gare||Train station|2|travel
l'avion||Plane|2|travel
la plage||Beach|2|travel
le travail||Work; job|2|work
le temps||Time; weather|2|time
la semaine||Week|2|time
le matin||Morning|2|time
le soir||Evening|2|time
heureux||Happy|2|feelings
triste||Sad|2|feelings
fatigué||Tired|2|feelings
la ville||City; town|2|places
le marché||Market|2|places
la rue||Street|2|places
acheter||To buy|2|verbs
parler||To speak|2|verbs
comprendre||To understand|2|verbs
apprendre||To learn|2|verbs
travailler||To work|2|verbs
dormir||To sleep|2|verbs
chercher||To look for|2|verbs
la cuisine||Kitchen; cooking|2|home
la chambre||Bedroom|2|home
le jardin||Garden|2|home
cher||Expensive; dear|2|adjectives
facile||Easy|2|adjectives
difficile||Difficult|2|adjectives
toujours||Always|2|basics
souvent||Often|2|basics
jamais||Never|2|basics
l'addition||The bill (at a restaurant)|2|food
le petit-déjeuner||Breakfast|2|food
le déjeuner||Lunch|2|food
la flânerie||Strolling with no aim, enjoying the city|3|culture
le dépaysement||The feeling of being out of your element abroad|3|culture
les retrouvailles||The joy of meeting again after a long time|3|feelings
l'esprit de l'escalier||Thinking of the perfect reply too late|3|culture
se débrouiller||To manage; to get by|3|verbs
réussir||To succeed|3|verbs
oublier||To forget|3|verbs
se souvenir||To remember|3|verbs
attendre||To wait|3|verbs
la confiance||Trust; confidence|3|feelings
la fierté||Pride|3|feelings
le souci||Worry|3|feelings
le rêve||Dream|3|feelings
l'avenir||The future|3|time
le chômage||Unemployment|3|work
l'entretien||Interview|3|work
la réunion||Meeting|3|work
pourtant||Yet; however|3|basics
d'ailleurs||Besides; by the way|3|basics
néanmoins||Nevertheless|3|basics
épuisé||Exhausted|3|feelings
étonnant||Surprising|3|adjectives
la bise||A cheek-kiss greeting|3|culture
le goûter||Afternoon snack|3|food
la boulangerie||Bakery|3|places
""",
'es': """
hola||Hello|1|greetings
gracias||Thank you|1|greetings
adiós||Goodbye|1|greetings
sí||Yes|1|basics
no||No|1|basics
por favor||Please|1|greetings
el agua||Water|1|food
el pan||Bread|1|food
la leche||Milk|1|food
la manzana||Apple|1|food
el queso||Cheese|1|food
la casa||House; home|1|home
la familia||Family|1|family
la madre||Mother|1|family
el padre||Father|1|family
el hermano||Brother|1|family
la hermana||Sister|1|family
el amigo||Friend|1|people
el perro||Dog|1|nature
el gato||Cat|1|nature
el libro||Book|1|school
la escuela||School|1|school
el día||Day|1|time
la noche||Night|1|time
hoy||Today|1|time
mañana||Tomorrow|1|time
ayer||Yesterday|1|time
grande||Big|1|adjectives
pequeño||Small|1|adjectives
bueno||Good|1|adjectives
rojo||Red|1|colours
azul||Blue|1|colours
verde||Green|1|colours
comer||To eat|1|verbs
beber||To drink|1|verbs
ir||To go|1|verbs
el viaje||Trip; journey|2|travel
la estación||Station|2|travel
el avión||Plane|2|travel
la playa||Beach|2|travel
el trabajo||Work; job|2|work
la semana||Week|2|time
la mañana||Morning|2|time
la tarde||Afternoon; evening|2|time
feliz||Happy|2|feelings
triste||Sad|2|feelings
cansado||Tired|2|feelings
la ciudad||City|2|places
el mercado||Market|2|places
la calle||Street|2|places
comprar||To buy|2|verbs
hablar||To speak|2|verbs
entender||To understand|2|verbs
aprender||To learn|2|verbs
trabajar||To work|2|verbs
dormir||To sleep|2|verbs
buscar||To look for|2|verbs
la cocina||Kitchen; cooking|2|home
el dormitorio||Bedroom|2|home
el jardín||Garden|2|home
caro||Expensive|2|adjectives
fácil||Easy|2|adjectives
difícil||Difficult|2|adjectives
siempre||Always|2|basics
a menudo||Often|2|basics
nunca||Never|2|basics
la cuenta||The bill (at a restaurant)|2|food
el desayuno||Breakfast|2|food
el almuerzo||Lunch|2|food
la sobremesa||Time spent chatting at the table after a meal|3|culture
la madrugada||The early hours after midnight|3|time
estrenar||To use or wear something for the first time|3|verbs
el antojo||A sudden craving|3|feelings
la vergüenza ajena||Feeling embarrassed for someone else|3|feelings
lograr||To achieve|3|verbs
olvidar||To forget|3|verbs
recordar||To remember|3|verbs
esperar||To wait; to hope|3|verbs
la confianza||Trust; confidence|3|feelings
el orgullo||Pride|3|feelings
la preocupación||Worry|3|feelings
el sueño||Dream; sleep|3|feelings
el porvenir||The future|3|time
el desempleo||Unemployment|3|work
la entrevista||Interview|3|work
la reunión||Meeting|3|work
sin embargo||However|3|basics
además||Besides; moreover|3|basics
aun así||Even so|3|basics
agotado||Exhausted|3|feelings
sorprendente||Surprising|3|adjectives
la siesta||An afternoon nap|3|culture
la panadería||Bakery|3|places
""",
'ja': """
こんにちは|konnichiwa|Hello|1|greetings
ありがとう|arigatō|Thank you|1|greetings
さようなら|sayōnara|Goodbye|1|greetings
はい|hai|Yes|1|basics
いいえ|iie|No|1|basics
お願いします|onegaishimasu|Please|1|greetings
水|mizu|Water|1|food
パン|pan|Bread|1|food
ご飯|gohan|Rice; a meal|1|food
牛乳|gyūnyū|Milk|1|food
りんご|ringo|Apple|1|food
家|ie|House; home|1|home
家族|kazoku|Family|1|family
母|haha|(My) mother|1|family
父|chichi|(My) father|1|family
兄|ani|(My) older brother|1|family
姉|ane|(My) older sister|1|family
友達|tomodachi|Friend|1|people
犬|inu|Dog|1|nature
猫|neko|Cat|1|nature
本|hon|Book|1|school
学校|gakkō|School|1|school
夜|yoru|Night|1|time
今日|kyō|Today|1|time
明日|ashita|Tomorrow|1|time
昨日|kinō|Yesterday|1|time
大きい|ōkii|Big|1|adjectives
小さい|chiisai|Small|1|adjectives
いい|ii|Good|1|adjectives
赤|aka|Red|1|colours
青|ao|Blue|1|colours
緑|midori|Green|1|colours
食べる|taberu|To eat|1|verbs
飲む|nomu|To drink|1|verbs
行く|iku|To go|1|verbs
旅行|ryokō|Trip; travel|2|travel
駅|eki|Train station|2|travel
飛行機|hikōki|Plane|2|travel
海|umi|Sea|2|travel
仕事|shigoto|Work; job|2|work
週|shū|Week|2|time
朝|asa|Morning|2|time
夕方|yūgata|Evening|2|time
嬉しい|ureshii|Happy; glad|2|feelings
悲しい|kanashii|Sad|2|feelings
疲れた|tsukareta|Tired|2|feelings
町|machi|Town|2|places
店|mise|Shop|2|places
道|michi|Road; way|2|places
買う|kau|To buy|2|verbs
話す|hanasu|To speak|2|verbs
分かる|wakaru|To understand|2|verbs
勉強する|benkyō suru|To study|2|verbs
働く|hataraku|To work|2|verbs
寝る|neru|To sleep|2|verbs
探す|sagasu|To look for|2|verbs
台所|daidokoro|Kitchen|2|home
部屋|heya|Room|2|home
庭|niwa|Garden|2|home
高い|takai|Expensive; tall|2|adjectives
簡単|kantan|Easy; simple|2|adjectives
難しい|muzukashii|Difficult|2|adjectives
いつも|itsumo|Always|2|basics
時間|jikan|Time|2|time
朝ご飯|asagohan|Breakfast|2|food
昼ご飯|hirugohan|Lunch|2|food
お会計|okaikei|The bill (at a restaurant)|2|food
木漏れ日|komorebi|Sunlight filtering through leaves|3|culture
生きがい|ikigai|A reason for being; what makes life worth living|3|culture
もったいない|mottainai|What a waste! (regret at wasting something)|3|culture
いただきます|itadakimasu|Said before eating: "I humbly receive"|3|culture
お疲れ様|otsukaresama|Thanks for your hard work|3|culture
頑張る|ganbaru|To do your best; to hang in there|3|verbs
忘れる|wasureru|To forget|3|verbs
覚える|oboeru|To remember; to memorise|3|verbs
待つ|matsu|To wait|3|verbs
信頼|shinrai|Trust|3|feelings
夢|yume|Dream|3|feelings
心配|shinpai|Worry|3|feelings
将来|shōrai|The future|3|time
会議|kaigi|Meeting|3|work
面接|mensetsu|Interview|3|work
でも|demo|But; however|3|basics
恥ずかしい|hazukashii|Embarrassed|3|feelings
懐かしい|natsukashii|Nostalgic|3|feelings
積ん読|tsundoku|Buying books and leaving them unread|3|culture
侘び寂び|wabi-sabi|Finding beauty in imperfection|3|culture
一期一会|ichigo ichie|Treasure each meeting; it will never come again|3|culture
森林浴|shinrin-yoku|Forest bathing: relaxing in nature|3|culture
驚く|odoroku|To be surprised|3|verbs
成功|seikō|Success|3|work
""",
'ko': """
안녕하세요|annyeonghaseyo|Hello|1|greetings
감사합니다|gamsahamnida|Thank you|1|greetings
안녕히 가세요|annyeonghi gaseyo|Goodbye (to someone leaving)|1|greetings
네|ne|Yes|1|basics
아니요|aniyo|No|1|basics
주세요|juseyo|Please give me|1|greetings
물|mul|Water|1|food
빵|ppang|Bread|1|food
밥|bap|Rice; a meal|1|food
우유|uyu|Milk|1|food
사과|sagwa|Apple; an apology|1|food
집|jip|House; home|1|home
가족|gajok|Family|1|family
엄마|eomma|Mum|1|family
아빠|appa|Dad|1|family
형|hyeong|Older brother (said by a male)|1|family
언니|eonni|Older sister (said by a female)|1|family
친구|chingu|Friend|1|people
개|gae|Dog|1|nature
고양이|goyangi|Cat|1|nature
책|chaek|Book|1|school
학교|hakgyo|School|1|school
밤|bam|Night|1|time
오늘|oneul|Today|1|time
내일|naeil|Tomorrow|1|time
어제|eoje|Yesterday|1|time
크다|keuda|To be big|1|adjectives
작다|jakda|To be small|1|adjectives
좋다|jota|To be good|1|adjectives
빨간색|ppalgansaek|Red|1|colours
파란색|paransaek|Blue|1|colours
초록색|choroksaek|Green|1|colours
먹다|meokda|To eat|1|verbs
마시다|masida|To drink|1|verbs
가다|gada|To go|1|verbs
여행|yeohaeng|Trip; travel|2|travel
역|yeok|Station|2|travel
비행기|bihaenggi|Plane|2|travel
바다|bada|Sea|2|travel
회사|hoesa|Company; the office|2|work
주|ju|Week|2|time
아침|achim|Morning; breakfast|2|time
저녁|jeonyeok|Evening; dinner|2|time
행복하다|haengbokhada|To be happy|2|feelings
슬프다|seulpeuda|To be sad|2|feelings
피곤하다|pigonhada|To be tired|2|feelings
도시|dosi|City|2|places
시장|sijang|Market|2|places
길|gil|Road; way|2|places
사다|sada|To buy|2|verbs
말하다|malhada|To speak|2|verbs
알다|alda|To know|2|verbs
공부하다|gongbuhada|To study|2|verbs
일하다|ilhada|To work|2|verbs
자다|jada|To sleep|2|verbs
찾다|chatda|To look for|2|verbs
부엌|bueok|Kitchen|2|home
방|bang|Room|2|home
정원|jeongwon|Garden|2|home
비싸다|bissada|To be expensive|2|adjectives
쉽다|swipda|To be easy|2|adjectives
어렵다|eoryeopda|To be difficult|2|adjectives
항상|hangsang|Always|2|basics
자주|jaju|Often|2|basics
시간|sigan|Time; an hour|2|time
점심|jeomsim|Lunch|2|food
계산서|gyesanseo|The bill (at a restaurant)|2|food
정|jeong|Deep affection that grows over time|3|culture
눈치|nunchi|Reading the room; sensing how others feel|3|culture
한|han|A deep, lingering sorrow or longing|3|culture
화이팅|hwaiting|Go for it! You can do it!|3|culture
수고하셨습니다|sugohasyeotseumnida|Thank you for your hard work|3|culture
잊다|itda|To forget|3|verbs
기억하다|gieokhada|To remember|3|verbs
기다리다|gidarida|To wait|3|verbs
신뢰|sinroe|Trust|3|feelings
꿈|kkum|Dream|3|feelings
걱정|geokjeong|Worry|3|feelings
미래|mirae|The future|3|time
회의|hoeui|Meeting|3|work
면접|myeonjeop|Interview|3|work
하지만|hajiman|But; however|3|basics
부끄럽다|bukkeureopda|To be shy; embarrassed|3|feelings
그립다|geuripda|To miss (someone or something)|3|feelings
놀라다|nollada|To be surprised|3|verbs
성공|seonggong|Success|3|work
대박|daebak|Awesome! Jackpot!|3|culture
열심히|yeolsimhi|Diligently; with all your effort|3|basics
잔소리|jansori|Nagging|3|culture
꿀팁|kkultip|A really useful tip ("honey tip")|3|culture
""",
'ar': """
مرحبا|marḥaban|Hello|1|greetings
شكرا|shukran|Thank you|1|greetings
مع السلامة|maʿa as-salāma|Goodbye|1|greetings
نعم|naʿam|Yes|1|basics
لا|lā|No|1|basics
من فضلك|min faḍlik|Please|1|greetings
ماء|māʾ|Water|1|food
خبز|khubz|Bread|1|food
حليب|ḥalīb|Milk|1|food
تفاحة|tuffāḥa|Apple|1|food
جبن|jubn|Cheese|1|food
بيت|bayt|House; home|1|home
عائلة|ʿāʾila|Family|1|family
أم|umm|Mother|1|family
أب|ab|Father|1|family
أخ|akh|Brother|1|family
أخت|ukht|Sister|1|family
صديق|ṣadīq|Friend|1|people
كلب|kalb|Dog|1|nature
قطة|qiṭṭa|Cat|1|nature
كتاب|kitāb|Book|1|school
مدرسة|madrasa|School|1|school
يوم|yawm|Day|1|time
ليل|layl|Night|1|time
اليوم|al-yawm|Today|1|time
غدا|ghadan|Tomorrow|1|time
أمس|ams|Yesterday|1|time
كبير|kabīr|Big|1|adjectives
صغير|ṣaghīr|Small|1|adjectives
جيد|jayyid|Good|1|adjectives
أحمر|aḥmar|Red|1|colours
أزرق|azraq|Blue|1|colours
أخضر|akhḍar|Green|1|colours
قهوة|qahwa|Coffee|1|food
شاي|shāy|Tea|1|food
سفر|safar|Travel|2|travel
محطة|maḥaṭṭa|Station|2|travel
طائرة|ṭāʾira|Plane|2|travel
بحر|baḥr|Sea|2|travel
عمل|ʿamal|Work|2|work
أسبوع|usbūʿ|Week|2|time
صباح|ṣabāḥ|Morning|2|time
مساء|masāʾ|Evening|2|time
سعيد|saʿīd|Happy|2|feelings
حزين|ḥazīn|Sad|2|feelings
متعب|mutʿab|Tired|2|feelings
مدينة|madīna|City|2|places
سوق|sūq|Market|2|places
شارع|shāriʿ|Street|2|places
مطبخ|maṭbakh|Kitchen|2|home
غرفة|ghurfa|Room|2|home
حديقة|ḥadīqa|Garden; park|2|home
غالي|ghālī|Expensive|2|adjectives
سهل|sahl|Easy|2|adjectives
صعب|ṣaʿb|Difficult|2|adjectives
دائما|dāʾiman|Always|2|basics
أحيانا|aḥyānan|Sometimes|2|basics
أبدا|abadan|Never|2|basics
وقت|waqt|Time|2|time
فطور|fuṭūr|Breakfast|2|food
غداء|ghadāʾ|Lunch|2|food
الحساب|al-ḥisāb|The bill (at a restaurant)|2|food
اشترى|ishtarā|He bought (to buy)|2|verbs
تكلم|takallama|He spoke (to speak)|2|verbs
فهم|fahima|He understood (to understand)|2|verbs
تعلم|taʿallama|He learned (to learn)|2|verbs
نام|nāma|He slept (to sleep)|2|verbs
إن شاء الله|in shāʾ allāh|God willing; hopefully|3|culture
ما شاء الله|mā shāʾ allāh|Wonderful! (said in admiration)|3|culture
طرب|ṭarab|Being deeply moved by music|3|culture
أهلا وسهلا|ahlan wa sahlan|Welcome!|3|culture
يلا|yallā|Let's go! Come on!|3|culture
خلاص|khalāṣ|Enough; it's done|3|culture
نسي|nasiya|He forgot (to forget)|3|verbs
تذكر|tadhakkara|He remembered (to remember)|3|verbs
انتظر|intaẓara|He waited (to wait)|3|verbs
ثقة|thiqa|Trust; confidence|3|feelings
حلم|ḥulm|Dream|3|feelings
قلق|qalaq|Worry|3|feelings
مستقبل|mustaqbal|The future|3|time
اجتماع|ijtimāʿ|Meeting|3|work
مقابلة|muqābala|Interview|3|work
لكن|lākin|But; however|3|basics
خجول|khajūl|Shy|3|feelings
مشتاق|mushtāq|Missing someone; longing|3|feelings
مفاجأة|mufājaʾa|Surprise|3|feelings
نجاح|najāḥ|Success|3|work
صبر|ṣabr|Patience|3|feelings
كرم|karam|Generosity; hospitality|3|culture
""",
}

# n | word | romanisation
NUMBERS = {
'fr': "1|un|\n2|deux|\n3|trois|\n4|quatre|\n5|cinq|\n6|six|\n7|sept|\n8|huit|\n9|neuf|\n10|dix|\n11|onze|\n12|douze|\n15|quinze|\n20|vingt|\n30|trente|\n50|cinquante|\n100|cent|",
'es': "1|uno|\n2|dos|\n3|tres|\n4|cuatro|\n5|cinco|\n6|seis|\n7|siete|\n8|ocho|\n9|nueve|\n10|diez|\n11|once|\n12|doce|\n15|quince|\n20|veinte|\n30|treinta|\n50|cincuenta|\n100|cien|",
'ja': "1|一|ichi\n2|二|ni\n3|三|san\n4|四|yon\n5|五|go\n6|六|roku\n7|七|nana\n8|八|hachi\n9|九|kyū\n10|十|jū\n11|十一|jūichi\n12|十二|jūni\n15|十五|jūgo\n20|二十|nijū\n30|三十|sanjū\n50|五十|gojū\n100|百|hyaku",
'ko': "1|일|il\n2|이|i\n3|삼|sam\n4|사|sa\n5|오|o\n6|육|yuk\n7|칠|chil\n8|팔|pal\n9|구|gu\n10|십|sip\n11|십일|sibil\n12|십이|sibi\n15|십오|sibo\n20|이십|isip\n30|삼십|samsip\n50|오십|osip\n100|백|baek",
'ar': "1|واحد|wāḥid\n2|اثنان|ithnān\n3|ثلاثة|thalātha\n4|أربعة|arbaʿa\n5|خمسة|khamsa\n6|ستة|sitta\n7|سبعة|sabʿa\n8|ثمانية|thamāniya\n9|تسعة|tisʿa\n10|عشرة|ʿashara\n11|أحد عشر|aḥada ʿashar\n12|اثنا عشر|ithnā ʿashar\n15|خمسة عشر|khamsata ʿashar\n20|عشرون|ʿishrūn\n30|ثلاثون|thalāthūn\n50|خمسون|khamsūn\n100|مائة|miʾa",
'hi': "1|एक|ek\n2|दो|do\n3|तीन|teen\n4|चार|chaar\n5|पाँच|paanch\n6|छह|chhah\n7|सात|saat\n8|आठ|aath\n9|नौ|nau\n10|दस|das\n11|ग्यारह|gyaarah\n12|बारह|baarah\n15|पंद्रह|pandrah\n20|बीस|bees\n30|तीस|tees\n50|पचास|pachaas\n100|सौ|sau",
}

# phrase | romanisation | meaning
PHRASES = {
'fr': """Comment ça va ?||How are you?
Ça va bien.||I'm fine.
Comment tu t'appelles ?||What's your name?
Je m'appelle…||My name is…
Enchanté.||Nice to meet you.
Excusez-moi.||Excuse me.
Désolé.||Sorry.
Je ne comprends pas.||I don't understand.
C'est combien ?||How much is it?
Où sont les toilettes ?||Where is the toilet?
À demain !||See you tomorrow!
Bonne nuit.||Good night.
J'ai faim.||I'm hungry.
Pouvez-vous m'aider ?||Can you help me?
Je ne sais pas.||I don't know.""",
'es': """¿Cómo estás?||How are you?
Estoy bien.||I'm fine.
¿Cómo te llamas?||What's your name?
Me llamo…||My name is…
Mucho gusto.||Nice to meet you.
Perdón.||Excuse me.
Lo siento.||Sorry.
No entiendo.||I don't understand.
¿Cuánto cuesta?||How much is it?
¿Dónde está el baño?||Where is the toilet?
¡Hasta mañana!||See you tomorrow!
Buenas noches.||Good night.
Tengo hambre.||I'm hungry.
¿Me puede ayudar?||Can you help me?
No sé.||I don't know.""",
'ja': """お元気ですか？|o-genki desu ka?|How are you?
元気です。|genki desu|I'm fine.
お名前は？|o-namae wa?|What's your name?
私の名前は…です。|watashi no namae wa … desu|My name is…
はじめまして。|hajimemashite|Nice to meet you.
すみません。|sumimasen|Excuse me.
ごめんなさい。|gomen nasai|Sorry.
分かりません。|wakarimasen|I don't understand.
いくらですか？|ikura desu ka?|How much is it?
トイレはどこですか？|toire wa doko desu ka?|Where is the toilet?
また明日！|mata ashita|See you tomorrow!
おやすみなさい。|oyasumi nasai|Good night.
お腹が空きました。|onaka ga sukimashita|I'm hungry.
手伝ってくれますか？|tetsudatte kuremasu ka?|Can you help me?
知りません。|shirimasen|I don't know.""",
'ko': """잘 지내요?|jal jinaeyo?|How are you?
좋아요.|joayo|I'm good.
이름이 뭐예요?|ireumi mwoyeyo?|What's your name?
제 이름은 …예요.|je ireumeun …yeyo|My name is…
만나서 반가워요.|mannaseo bangawoyo|Nice to meet you.
저기요.|jeogiyo|Excuse me.
미안해요.|mianhaeyo|Sorry.
이해가 안 돼요.|ihaega an dwaeyo|I don't understand.
얼마예요?|eolmayeyo?|How much is it?
화장실이 어디예요?|hwajangsiri eodiyeyo?|Where is the toilet?
내일 봐요!|naeil bwayo|See you tomorrow!
잘 자요.|jal jayo|Good night.
배고파요.|baegopayo|I'm hungry.
도와주실 수 있어요?|dowajusil su isseoyo?|Can you help me?
몰라요.|mollayo|I don't know.""",
'ar': """كيف حالك؟|kayfa ḥāluk?|How are you?
أنا بخير.|anā bikhayr|I'm fine.
ما اسمك؟|mā ismuk?|What's your name?
اسمي…|ismī…|My name is…
تشرفنا.|tasharrafnā|Nice to meet you.
عفوا.|ʿafwan|Excuse me; you're welcome.
آسف.|āsif|Sorry.
لا أفهم.|lā afham|I don't understand.
بكم هذا؟|bikam hādhā?|How much is it?
أين الحمام؟|ayna al-ḥammām?|Where is the toilet?
إلى اللقاء غدا!|ilā al-liqāʾ ghadan|See you tomorrow!
تصبح على خير.|tuṣbiḥ ʿalā khayr|Good night.
أنا جائع.|anā jāʾiʿ|I'm hungry.
هل يمكنك مساعدتي؟|hal yumkinuka musāʿadatī?|Can you help me?
لا أعرف.|lā aʿrif|I don't know.""",
'hi': """आप कैसे हैं?|aap kaise hain?|How are you?
मैं ठीक हूँ।|main theek hoon|I'm fine.
आपका नाम क्या है?|aapka naam kya hai?|What's your name?
मेरा नाम … है।|mera naam … hai|My name is…
आपसे मिलकर खुशी हुई।|aapse milkar khushi hui|Nice to meet you.
माफ़ कीजिए।|maaf kijiye|Excuse me; sorry.
मुझे समझ नहीं आया।|mujhe samajh nahin aaya|I don't understand.
यह कितने का है?|yah kitne ka hai?|How much is it?
शौचालय कहाँ है?|shauchalay kahaan hai?|Where is the toilet?
कल मिलते हैं!|kal milte hain|See you tomorrow!
शुभ रात्रि।|shubh raatri|Good night.
मुझे भूख लगी है।|mujhe bhookh lagi hai|I'm hungry.
क्या आप मेरी मदद कर सकते हैं?|kya aap meri madad kar sakte hain?|Can you help me?
मुझे नहीं पता।|mujhe nahin pata|I don't know.
धन्यवाद।|dhanyavaad|Thank you.""",
}


def words(lang):
    out = []
    for line in WORDS.get(lang, '').strip().splitlines():
        w, rom, meaning, level, topic = [p.strip() for p in line.split('|')]
        out.append({'word': w, 'roman': rom, 'meaning': meaning, 'level': int(level), 'topic': topic})
    return out


def numbers(lang):
    out = []
    for line in NUMBERS[lang].strip().splitlines():
        n, w, rom = line.split('|')
        out.append((int(n), w, rom))
    return out


def phrases(lang):
    out = []
    for line in PHRASES[lang].strip().splitlines():
        p, rom, meaning = line.split('|')
        out.append((p, rom, meaning))
    return out
