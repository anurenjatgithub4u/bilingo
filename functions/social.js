// Friends and weekly leagues.
//
// The app writes users/{uid}.league = {week, xp, optIn, name, streak}. This
// keeps publicProfiles/{uid} (name, streak, week's XP, tier) for friends,
// places opted-in learners in a group of up to 30 per tier each week, and
// at the start of a week moves the top up and the bottom down. Friend
// requests by invite code become mutual friends.
const { onDocumentWritten, onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { logger } = require('firebase-functions');
const admin = require('firebase-admin');
const { TIERS, GROUP_SIZE, weekId, tierChange, ranked, cleanName } = require('./league_rules');

function db() {
  if (!admin.apps.some((a) => a?.name === '[DEFAULT]')) admin.initializeApp();
  return admin.firestore();
}

function tierOf(data) {
  const t = Number(data.leagueTier);
  return Number.isInteger(t) && t >= 0 && t < TIERS.length ? t : 0;
}

/** Puts [uid] in an open group of their tier for [week]; returns its id. */
async function placeInGroup(store, uid, week, tier, member) {
  return store.runTransaction(async (tx) => {
    const open = await tx.get(
      store.collection('leagues')
        .where('week', '==', week)
        .where('tier', '==', tier)
        .where('full', '==', false)
        .limit(1),
    );
    const ref = open.empty
      ? store.collection('leagues').doc(`${week}_${tier}_${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`)
      : open.docs[0].ref;
    const size = open.empty ? 0 : open.docs[0].get('size') || 0;
    tx.set(ref, {
      week,
      tier,
      size: size + 1,
      full: size + 1 >= GROUP_SIZE,
      settled: false,
      memberIds: admin.firestore.FieldValue.arrayUnion(uid),
      members: { [uid]: member },
    }, { merge: true });
    tx.set(store.collection('users').doc(uid), { leagueId: ref.id }, { merge: true });
    return ref.id;
  });
}

const onUserLeague = onDocumentWritten('users/{uid}', async (event) => {
  const after = event.data && event.data.after;
  if (!after || !after.exists) return;
  const uid = event.params.uid;
  const data = after.data();
  const league = data.league || {};
  const store = db();
  const week = weekId(new Date());
  const thisWeek = league.week === week;
  const xp = thisWeek ? Math.max(0, Math.floor(Number(league.xp) || 0)) : 0;
  const name = cleanName(league.name);
  const tier = tierOf(data);

  await store.collection('publicProfiles').doc(uid).set({
    name,
    streak: Math.max(0, Math.floor(Number(league.streak) || 0)),
    week,
    weekXp: xp,
    tier,
    inLeague: league.optIn === true,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  if (league.optIn !== true || xp <= 0) return;
  const member = { name, xp };
  const id = data.leagueId;
  if (typeof id === 'string' && id.startsWith(`${week}_`)) {
    await store.collection('leagues').doc(id).update({ [`members.${uid}`]: member });
  } else {
    await placeInGroup(store, uid, week, tier, member);
  }
});

const onFriendRequest = onDocumentCreated('users/{uid}/friendRequests/{code}', async (event) => {
  const uid = event.params.uid;
  const code = String(event.params.code || '').toUpperCase();
  const store = db();
  const owner = await store.collection('referralCodes').doc(code).get();
  const friend = owner.exists ? owner.get('uid') : null;
  const request = event.data && event.data.ref;
  if (!friend || friend === uid) {
    if (request) await request.set({ result: friend ? 'own-code' : 'unknown-code' }, { merge: true });
    return;
  }
  const since = admin.firestore.FieldValue.serverTimestamp();
  const batch = store.batch();
  batch.set(store.collection('users').doc(uid).collection('friends').doc(friend), { since });
  batch.set(store.collection('users').doc(friend).collection('friends').doc(uid), { since });
  if (request) batch.set(request, { result: 'added', friend }, { merge: true });
  await batch.commit();
});

/** Monday morning: last week's groups move their top up and bottom down. */
const weeklyLeagues = onSchedule({ schedule: '5 0 * * 1', timeZone: 'Etc/UTC' }, async () => {
  const store = db();
  const lastWeek = weekId(new Date(Date.now() - 24 * 60 * 60 * 1000));
  const groups = await store.collection('leagues')
    .where('week', '==', lastWeek)
    .where('settled', '==', false)
    .get();
  for (const group of groups.docs) {
    const tier = group.get('tier') || 0;
    const members = Object.entries(group.get('members') || {})
      .map(([uid, m]) => ({ uid, xp: Number(m && m.xp) || 0 }));
    const order = ranked(members);
    const batch = store.batch();
    order.forEach((m, rank) => {
      const change = tierChange(rank, order.length, m.xp, tier);
      batch.set(store.collection('users').doc(m.uid), {
        leagueTier: Math.min(TIERS.length - 1, Math.max(0, tier + change)),
        leagueResult: { week: lastWeek, rank: rank + 1, size: order.length, change },
      }, { merge: true });
    });
    batch.update(group.ref, { settled: true });
    await batch.commit();
  }
  logger.info('Settled leagues', { week: lastWeek, groups: groups.size });
});

module.exports = { onUserLeague, onFriendRequest, weeklyLeagues };
