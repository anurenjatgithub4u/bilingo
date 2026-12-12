# Makes the Malayalam voiceover with ElevenLabs and its word timings.
# Reads ELEVENLABS_API_KEY from ../reel-scroll-story/.env; never prints it.
#   python -X utf8 make_vo.py
import base64, json, os, sys, urllib.error, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ENV = os.path.join(HERE, "..", "reel-scroll-story", ".env")
OUT = os.path.join(HERE, "assets", "voice")
VOICE = "yK5OyHRDkLof80lsqkUP"  # Ajay, as in the other Malayalam reels

key = None
for line in open(ENV, encoding="utf-8"):
    if line.strip().startswith("ELEVENLABS_API_KEY"):
        key = line.split("=", 1)[1].strip().strip('"').strip("'")
if not key:
    sys.exit("ELEVENLABS_API_KEY not found in .env")

# The script, with English words written in Malayalam letters so they are
# said the way a Malayali says them.
text = (
    "അവന് ഒരുപാട് ഡ്രീംസ് ഉണ്ട്... ലൈഫിൽ എന്തെങ്കിലുമൊക്കെ അച്ചീവ് ചെയ്യണം എന്നൊക്കെ ആഗ്രഹമുണ്ട്. "
    "പക്ഷേ, ദിവസത്തിന്റെ വലിയൊരു ഭാഗം പോകുന്നത് ഈ റീൽസ് സ്ക്രോൾ ചെയ്താണ്! "
    "ഒരു റീൽ കഴിഞ്ഞാൽ അടുത്ത റീൽ... പിന്നെ അടുത്തത്... അങ്ങനെ മണിക്കൂറുകൾ പോകുന്നത് പോലും അവൻ അറിയുന്നില്ല. "
    "അങ്ങനെയിരിക്കെ ഒരു ദിവസം അവന്റെ ഫോണിൽ ഒരു നോട്ടിഫിക്കേഷൻ വന്നു... "
    "അപ്പോഴാണ് അവൻ ബൈലിംഗോയെക്കുറിച്ച് അറിയുന്നത്! "
    "നമ്മൾ സമയം കൂടുതൽ ചെലവഴിക്കുന്ന ആപ്പ്സിന് ഒരു യൂസേജ് ലിമിറ്റ് സെറ്റ് ചെയ്യാം. "
    "ലിമിറ്റ് കഴിഞ്ഞാൽ ബൈലിംഗോ ഒരു റിമൈൻഡർ നൽകും. ഒപ്പം ആ സമയം പുതിയ കാര്യങ്ങൾ പഠിക്കാനും അവസരം! "
    "ഇംഗ്ലീഷ്, ജർമ്മൻ വൊക്കാബുലറി മുതൽ പി എസ് സി, യു പി എസ് സി, ജെ ഇ ഇ പോലുള്ള കോമ്പറ്റീറ്റീവ് എക്സാം ലേണിങ് വരെ... ഒരുപാട് കാര്യങ്ങൾ പഠിക്കാം. "
    "ഇനി ഓരോ ദിവസവും കുറച്ച് സമയം നമുക്കായി മാറ്റിവെച്ചാലോ? "
    "ബൈലിംഗോ... Make every unlock count!"
)

body = json.dumps({
    "text": text,
    "model_id": "eleven_v4",
    "voice_settings": {"stability": 0.45, "similarity_boost": 0.8, "style": 0.5, "speed": 1.12},
}).encode()
req = urllib.request.Request(
    f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE}/with-timestamps?output_format=mp3_44100_128",
    data=body,
    headers={"xi-api-key": key, "Content-Type": "application/json"},
)
try:
    r = json.load(urllib.request.urlopen(req, timeout=170))
except urllib.error.HTTPError as e:
    sys.exit(f"ElevenLabs error {e.code}: {e.read()[:300]!r}")

os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, "vo_raw.mp3"), "wb").write(base64.b64decode(r["audio_base64"]))
a = r.get("alignment") or r.get("normalized_alignment")
words, cur, s, last = [], "", None, 0
for c, a0, a1 in zip(a["characters"], a["character_start_times_seconds"], a["character_end_times_seconds"]):
    if c.isspace():
        if cur:
            words.append({"w": cur, "s": round(s, 3), "e": round(last, 3)})
            cur = ""
    else:
        if not cur:
            s = a0
        cur += c
        last = a1
if cur:
    words.append({"w": cur, "s": round(s, 3), "e": round(last, 3)})
json.dump(words, open(os.path.join(OUT, "words_raw.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
print(len(words), "words,", words[-1]["e"], "s")
