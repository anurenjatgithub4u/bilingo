// Weekly leagues: rules free of Firebase so they can be tested. The app's
// lib/services/social_store.dart works out the week the same way.

const TIERS = ['Bronze', 'Silver', 'Gold', 'Emerald', 'Diamond'];
const GROUP_SIZE = 30;
const PROMOTE = 7;
const DEMOTE = 5;

/** The ISO week of [date] in UTC, as "2026-W51". Weeks start on Monday. */
function weekId(date) {
  const d = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
  // Thursday of this week decides its year.
  const day = d.getUTCDay() || 7;
  d.setUTCDate(d.getUTCDate() + 4 - day);
  const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  const week = Math.ceil(((d - yearStart) / 86400000 + 1) / 7);
  return `${d.getUTCFullYear()}-W${String(week).padStart(2, '0')}`;
}

/**
 * How [rank] (0 first) of [size] with [xp] this week moves at the end of
 * it: +1 up a tier, -1 down, 0 stays. Nobody moves up with no XP, and a
 * small group demotes only those with none.
 */
function tierChange(rank, size, xp, tier) {
  if (xp > 0 && rank < PROMOTE && tier < TIERS.length - 1) return 1;
  const demoteFrom = Math.max(PROMOTE, size - DEMOTE);
  if (tier > 0 && (xp === 0 || (rank >= demoteFrom && size > PROMOTE + DEMOTE))) return -1;
  return 0;
}

/** [members] ({uid, xp}) ranked: most XP first, ties by uid for stability. */
function ranked(members) {
  return [...members].sort((a, b) => (b.xp - a.xp) || (a.uid < b.uid ? -1 : 1));
}

/** A shown name: trimmed, at most 20 characters, never empty. */
function cleanName(name) {
  const n = String(name || '').replace(/\s+/g, ' ').trim().slice(0, 20);
  return n || 'Learner';
}

module.exports = { TIERS, GROUP_SIZE, PROMOTE, DEMOTE, weekId, tierChange, ranked, cleanName };
