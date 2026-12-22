// The Premium tutor chat. The app sends the recent messages; this checks
// the learner is signed in and Premium, keeps a daily cap so one account
// can't run up the AI bill, and returns the tutor's reply with any fix of
// the learner's last sentence.
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret, defineString, defineInt } = require('firebase-functions/params');
const { logger } = require('firebase-functions');
const admin = require('firebase-admin');
const { cleanMessages, systemPrompt, REPLY_SCHEMA, isPremium, dayKey } = require('./tutor_rules');

const OPENAI_API_KEY = defineSecret('OPENAI_API_KEY');
const OPENAI_MODEL = defineString('OPENAI_MODEL', { default: 'gpt-4o-mini' });

/** Messages one learner may send a day; normal use stays far below it. */
const TUTOR_DAILY_CAP = defineInt('TUTOR_DAILY_CAP', { default: 150 });

async function countToday(db, uid, cap) {
  const ref = db.collection('tutorUsage').doc(`${uid}_${dayKey(Date.now())}`);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const used = snap.exists ? snap.get('count') ?? 0 : 0;
    if (used >= cap) return false;
    tx.set(ref, { uid, count: used + 1, at: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
    return true;
  });
}

exports.tutorChat = onCall(
  { secrets: [OPENAI_API_KEY], timeoutSeconds: 60, memory: '256MiB', maxInstances: 20 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
    if (!admin.apps.some((a) => a?.name === '[DEFAULT]')) admin.initializeApp();
    const db = admin.firestore();

    const user = await db.collection('users').doc(uid).get();
    if (!isPremium(user.exists ? user.data() : null, Date.now())) {
      throw new HttpsError('permission-denied', 'The tutor chat is part of Premium.');
    }

    const { lang, level, scenario, messages } = request.data ?? {};
    const clean = cleanMessages(messages);
    if (!clean.length || clean[clean.length - 1].role !== 'user') {
      throw new HttpsError('invalid-argument', 'Nothing to answer.');
    }
    if (!(await countToday(db, uid, TUTOR_DAILY_CAP.value()))) {
      throw new HttpsError('resource-exhausted', 'Daily limit reached.');
    }

    const res = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${OPENAI_API_KEY.value()}`,
      },
      body: JSON.stringify({
        model: OPENAI_MODEL.value(),
        max_tokens: 400,
        messages: [
          { role: 'system', content: systemPrompt(lang, level, scenario) },
          ...clean.map((m) => ({ role: m.role === 'user' ? 'user' : 'assistant', content: m.text })),
        ],
        response_format: {
          type: 'json_schema',
          json_schema: { name: 'tutor_reply', strict: true, schema: REPLY_SCHEMA },
        },
      }),
      signal: AbortSignal.timeout(45000),
    });
    if (!res.ok) {
      logger.error('Tutor reply failed', { status: res.status, body: (await res.text()).slice(0, 300) });
      throw new HttpsError('unavailable', 'The tutor is busy. Try again.');
    }
    const data = await res.json();
    try {
      return JSON.parse(data.choices[0].message.content);
    } catch (e) {
      logger.error('Tutor reply unreadable', { message: e.message });
      throw new HttpsError('internal', 'The tutor got muddled. Try again.');
    }
  },
);
