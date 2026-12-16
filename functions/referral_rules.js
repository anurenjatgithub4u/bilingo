// The rules of the invite reward, free of Firebase so they can be tested.

/** Letters and digits without ones easy to mix up (0/O, 1/I/L). */
const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 6;
const REWARD_DAYS = 7;
const DAY_MS = 24 * 60 * 60 * 1000;

/** Only learners who joined recently count as invited. */
const NEW_USER_DAYS = 14;

/** Rewards an inviter can earn, to blunt abuse with throwaway accounts. */
const MAX_REFERRALS = 30;

/** A random code, from [random] returning numbers in [0, 1). */
function makeCode(random = Math.random) {
  let code = '';
  for (let i = 0; i < CODE_LENGTH; i++) {
    code += ALPHABET[Math.floor(random() * ALPHABET.length)];
  }
  return code;
}

/** [until] extended by the reward, counted from now if it already ran out. */
function extend(until, now) {
  const from = until && until > now ? until : now;
  return from + REWARD_DAYS * DAY_MS;
}

/**
 * Decides whether a referral pays out. All times are milliseconds.
 * Returns { ok: true } or { ok: false, reason }.
 */
function judgeReferral({ inviteeUid, inviterUid, inviteeCreatedAt, inviterReferrals, now }) {
  if (!inviterUid) return { ok: false, reason: 'unknown-code' };
  if (inviterUid === inviteeUid) return { ok: false, reason: 'own-code' };
  if (!inviteeCreatedAt || now - inviteeCreatedAt > NEW_USER_DAYS * DAY_MS) {
    return { ok: false, reason: 'not-new' };
  }
  if ((inviterReferrals || 0) >= MAX_REFERRALS) {
    return { ok: false, reason: 'inviter-limit' };
  }
  return { ok: true };
}

module.exports = { makeCode, extend, judgeReferral, ALPHABET, CODE_LENGTH, REWARD_DAYS, DAY_MS, NEW_USER_DAYS, MAX_REFERRALS };
