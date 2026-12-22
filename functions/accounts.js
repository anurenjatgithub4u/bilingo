// A deleted account: removes what the app itself may not touch.
//
// The app deletes users/{uid} and its history, then the account
// (lib/services/account.dart). That starts this, which clears the learner's
// place in league groups, their public profile, their invite code and their
// entry in each friend's list. It also covers accounts deleted from the
// Firebase console.
const { auth } = require('firebase-functions/v1');
const { logger } = require('firebase-functions');
const admin = require('firebase-admin');

const onAccountDeleted = auth.user().onDelete(async (user) => {
  if (!admin.apps.some((a) => a?.name === '[DEFAULT]')) admin.initializeApp();
  const db = admin.firestore();
  const uid = user.uid;
  const { FieldValue } = admin.firestore;
  const me = db.collection('users').doc(uid);

  // Read first: deleting the learner's document takes this list with it.
  const friends = await me.collection('friends').get();
  await Promise.all(friends.docs.map((f) =>
    db.collection('users').doc(f.id).collection('friends').doc(uid).delete()));

  const groups = await db.collection('leagues').where('memberIds', 'array-contains', uid).get();
  await Promise.all(groups.docs.map((g) => g.ref.update({
    memberIds: FieldValue.arrayRemove(uid),
    [`members.${uid}`]: FieldValue.delete(),
    size: FieldValue.increment(-1),
    full: false,
  })));

  const codes = await db.collection('referralCodes').where('uid', '==', uid).get();
  await Promise.all(codes.docs.map((c) => c.ref.delete()));

  await db.recursiveDelete(me);
  await db.collection('publicProfiles').doc(uid).delete();
  logger.info('Deleted account data', {
    friends: friends.size, groups: groups.size, codes: codes.size,
  });
});

module.exports = { onAccountDeleted };
