const test = require('node:test');
const assert = require('node:assert');
const { TIERS, weekId, tierChange, ranked, cleanName } = require('./league_rules');

test('ISO weeks, Monday to Sunday, across the new year', () => {
  assert.strictEqual(weekId(new Date(Date.UTC(2026, 11, 14))), '2026-W51'); // Monday
  assert.strictEqual(weekId(new Date(Date.UTC(2026, 11, 20, 23))), '2026-W51'); // Sunday
  assert.strictEqual(weekId(new Date(Date.UTC(2026, 11, 21))), '2026-W52');
  assert.strictEqual(weekId(new Date(Date.UTC(2027, 0, 1))), '2026-W53');
  assert.strictEqual(weekId(new Date(Date.UTC(2027, 0, 4))), '2027-W01');
  assert.strictEqual(weekId(new Date(Date.UTC(2024, 11, 30))), '2025-W01');
});

test('the top seven go up, the bottom five go down', () => {
  assert.strictEqual(tierChange(0, 30, 500, 1), 1);
  assert.strictEqual(tierChange(6, 30, 100, 1), 1);
  assert.strictEqual(tierChange(7, 30, 100, 1), 0);
  assert.strictEqual(tierChange(25, 30, 10, 1), -1);
  assert.strictEqual(tierChange(24, 30, 10, 1), 0);
});

test('the edges: no XP never promotes, no tier below the first or above the last', () => {
  assert.strictEqual(tierChange(0, 30, 0, 1), -1);
  assert.strictEqual(tierChange(29, 30, 10, 0), 0);
  assert.strictEqual(tierChange(0, 30, 900, TIERS.length - 1), 0);
});

test('a small group demotes only those with no XP', () => {
  assert.strictEqual(tierChange(9, 10, 5, 2), 0);
  assert.strictEqual(tierChange(9, 10, 0, 2), -1);
});

test('ranking and names', () => {
  const r = ranked([{ uid: 'b', xp: 10 }, { uid: 'a', xp: 10 }, { uid: 'c', xp: 30 }]);
  assert.deepStrictEqual(r.map((m) => m.uid), ['c', 'a', 'b']);
  assert.strictEqual(cleanName('  Anu   S  '), 'Anu S');
  assert.strictEqual(cleanName(''), 'Learner');
  assert.strictEqual(cleanName('x'.repeat(40)).length, 20);
});
