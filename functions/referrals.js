// Invite a friend: both get a week of Premium.
//
// The app asks for a code by setting users/{uid}.wantsInviteCode, and names
// the code it was invited with in users/{uid}.referredBy. Firestore rules
// stop the app writing inviteCode, referrals, bonusPremiumUntil or the
// result fields, so only this function grants anything.
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { logger } = require('firebase-functions');
const admin = require('firebase-admin');

const { makeCode, extend, judgeReferral } = require('./referral_rules');

function millis(t) {
  return t && typeof t.toMillis === 'function' ? t.toMillis() : null;
}

async function giveCode(db, uid) {
  for (let attempt = 0; attempt < 6; attempt++) {
    const code = makeCode();
    const codeRef = db.collection('referralCodes').doc(code);
    const done = await db.runTransaction(async (tx) => {
      const taken = await tx.get(codeRef);
      if (taken.exists) return false;
      tx.set(codeRef, { uid, createdAt: admin.firestore.FieldValue.serverTimestamp() });
      tx.set(db.collection('users').doc(uid), { inviteCode: code }, { merge: true });
      return true;
    });
    if (done) return code;
  }
  logger.warn('Could not find a free invite code', { uid });
  return null;
}

async function settleReferral(db, uid, code) {
  const inviteeRef = db.collection('users').doc(uid);
  const codeSnap = await db.collection('referralCodes').doc(code).get();
  const inviterUid = codeSnap.exists ? codeSnap.get('uid') : null;
  let createdAt = null;
  try {
    // The account's real creation time, not anything the app wrote.
    createdAt = Date.parse((await admin.auth().getUser(uid)).metadata.creationTime);
  } catch (e) {
    logger.warn('No auth record for invitee', { uid });
  }
  await db.runTransaction(async (tx) => {
    const invitee = await tx.get(inviteeRef);
    if (invitee.get('referralRewarded') === true || invitee.get('referralResult')) return;
    const inviterRef = inviterUid ? db.collection('users').doc(inviterUid) : null;
    const inviter = inviterRef ? await tx.get(inviterRef) : null;
    const now = Date.now();
    const verdict = judgeReferral({
      inviteeUid: uid,
      inviterUid,
      inviteeCreatedAt: createdAt,
      inviterReferrals: inviter ? inviter.get('referrals') : 0,
      now,
    });
    if (!verdict.ok) {
      tx.set(inviteeRef, { referralResult: verdict.reason }, { merge: true });
      return;
    }
    const ts = (ms) => admin.firestore.Timestamp.fromMillis(ms);
    tx.set(inviteeRef, {
      referralRewarded: true,
      referralResult: 'rewarded',
      bonusPremiumUntil: ts(extend(millis(invitee.get('bonusPremiumUntil')), now)),
    }, { merge: true });
    tx.set(inviterRef, {
      referrals: (inviter.get('referrals') || 0) + 1,
      bonusPremiumUntil: ts(extend(millis(inviter.get('bonusPremiumUntil')), now)),
    }, { merge: true });
  });
}

const onUserWritten = onDocumentWritten('users/{uid}', async (event) => {
  const after = event.data && event.data.after;
  if (!after || !after.exists) return;
  const uid = event.params.uid;
  if (!admin.apps.some((a) => a?.name === '[DEFAULT]')) admin.initializeApp();
  const db = admin.firestore();
  const data = after.data();
  if (data.wantsInviteCode === true && !data.inviteCode) {
    await giveCode(db, uid);
  }
  const before = event.data.before && event.data.before.exists ? event.data.before.data() : {};
  if (typeof data.referredBy === 'string' && !before.referredBy && !data.referralResult) {
    await settleReferral(db, uid, data.referredBy);
  }
});

module.exports = { onUserWritten };
