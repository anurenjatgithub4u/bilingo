const test = require('node:test');
const assert = require('node:assert');
const { makeCode, extend, judgeReferral, ALPHABET, REWARD_DAYS, DAY_MS, MAX_REFERRALS } = require('./referral_rules');

test('codes are six characters from the clear alphabet', () => {
  for (let i = 0; i < 200; i++) {
    const code = makeCode();
    assert.match(code, /^[A-HJKMNP-Z2-9]{6}$/);
    for (const ch of code) assert.ok(ALPHABET.includes(ch));
  }
});

test('the reward extends running Premium, or starts from now', () => {
  const now = 1_000_000_000_000;
  assert.strictEqual(extend(null, now), now + REWARD_DAYS * DAY_MS);
  assert.strictEqual(extend(now - DAY_MS, now), now + REWARD_DAYS * DAY_MS);
  assert.strictEqual(extend(now + 3 * DAY_MS, now), now + (3 + REWARD_DAYS) * DAY_MS);
});

test('a referral pays only for a new learner with someone else\'s code', () => {
  const now = 1_000_000_000_000;
  const base = { inviteeUid: 'a', inviterUid: 'b', inviteeCreatedAt: now - DAY_MS, inviterReferrals: 0, now };
  assert.deepStrictEqual(judgeReferral(base), { ok: true });
  assert.strictEqual(judgeReferral({ ...base, inviterUid: null }).reason, 'unknown-code');
  assert.strictEqual(judgeReferral({ ...base, inviterUid: 'a' }).reason, 'own-code');
  assert.strictEqual(judgeReferral({ ...base, inviteeCreatedAt: now - 30 * DAY_MS }).reason, 'not-new');
  assert.strictEqual(judgeReferral({ ...base, inviteeCreatedAt: null }).reason, 'not-new');
  assert.strictEqual(judgeReferral({ ...base, inviterReferrals: MAX_REFERRALS }).reason, 'inviter-limit');
});
