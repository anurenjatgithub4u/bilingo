// Pure rules for the Premium tutor chat, kept apart so they can be tested
// without Firebase.

const NAMES = {
  en: 'English', de: 'German', fr: 'French', es: 'Spanish',
  hi: 'Hindi', ja: 'Japanese', ko: 'Korean', ar: 'Arabic',
};
const LEVELS = { 1: 'beginner (A1-A2)', 2: 'intermediate (B1)', 3: 'advanced (B2-C1)' };

/** Roleplays the app offers, by id; anything else is ignored. */
const SCENARIOS = {
  cafe: 'You are a friendly waiter in a café. The learner is ordering.',
  doctor: 'You are a doctor. The learner is a patient describing how they feel.',
  interview: 'You are interviewing the learner for a job. Ask about their experience.',
  handover: 'You are a nurse at shift handover. The learner is the nurse taking over and asks about patients.',
  flat: 'You are a landlord. The learner calls about a flat to rent.',
  neighbour: 'You are a new neighbour making small talk with the learner.',
};

const MAX_MESSAGES = 16;
const MAX_CHARS = 600;

/** The last few messages, trimmed, with only known roles. */
function cleanMessages(messages) {
  if (!Array.isArray(messages)) return [];
  return messages
    .filter((m) => m && (m.role === 'user' || m.role === 'tutor') && typeof m.text === 'string')
    .map((m) => ({ role: m.role, text: m.text.trim().slice(0, MAX_CHARS) }))
    .filter((m) => m.text.length > 0)
    .slice(-MAX_MESSAGES);
}

function systemPrompt(lang, level, scenario) {
  const language = NAMES[lang] ?? 'English';
  const lvl = LEVELS[level] ?? LEVELS[1];
  const role = SCENARIOS[scenario];
  return [
    `You are Word Boo, BiLingo's friendly ${language} tutor, a little ghost. The learner is ${lvl}.`,
    role
      ? `Roleplay: ${role} Stay in character and reply in ${language} at the learner's level, then add a short English hint in brackets if they may struggle.`
      : `Chat naturally. Reply mostly in ${language} at the learner's level, explaining in simple English when they ask or seem stuck.`,
    'Keep replies short: at most 3 sentences. Be warm and encouraging. End with a question to keep them talking.',
    `If the learner's last message has a mistake in ${language}, put their sentence in "wrong" and the corrected one in "right", and mention the fix kindly in "reply". Otherwise leave both empty.`,
    `If your reply uses a useful new ${language} word, put it in "word" (with its article for German nouns) and its English meaning in "wordMeaning". Otherwise leave both empty.`,
    'Stay on language learning. Refuse anything harmful, and never ask for personal details.',
  ].join(' ');
}

const REPLY_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['reply', 'wrong', 'right', 'word', 'wordMeaning'],
  properties: {
    reply: { type: 'string' },
    wrong: { type: 'string' },
    right: { type: 'string' },
    word: { type: 'string' },
    wordMeaning: { type: 'string' },
  },
};

function millis(v) {
  if (!v) return 0;
  if (typeof v.toMillis === 'function') return v.toMillis();
  if (typeof v === 'number') return v;
  return 0;
}

/**
 * Premium from a store purchase the app recorded, or days earned by
 * inviting friends (written only by the server).
 */
function isPremium(user, now) {
  if (!user) return false;
  if (user.premium && user.premium.active === true) return true;
  return millis(user.bonusPremiumUntil) > now;
}

/** The UTC day, for the daily cap. */
function dayKey(now) {
  return new Date(now).toISOString().slice(0, 10);
}

module.exports = { cleanMessages, systemPrompt, REPLY_SCHEMA, isPremium, dayKey, SCENARIOS, MAX_MESSAGES };
