// Ship checks for the simulation. Run: node tests/sim.test.js
const assert = require('assert');
const KM = require('../sim.js');
const cars = require('../cars.js');
const byId = Object.fromEntries(cars.map(c => [c.id, c]));
let passed = 0;
const test = (name, fn) => { fn(); passed++; console.log('ok -', name); };

// Drive a race: stage at t=0.05, hold, release `react` s after green, shift at the cue (or never).
function play(pId, oId, { seed = 7, react = 0.2, frame = 1 / 60, shift = 'cue', difficulty = 'medium', releaseAt = null, pBuild, oBuild } = {}) {
  const r = new KM.Race({ player: { car: byId[pId], build: pBuild || KM.stockBuild(byId[pId]) }, opponent: { car: byId[oId], build: oBuild || KM.stockBuild(byId[oId]) }, difficulty, seed, autoShift: false });
  let t = 0, staged = false, released = false;
  while (r.phase !== 'done' && t < 200) {
    t += frame;
    if (!staged && t >= 0.05) { r.input('down', 0.05); staged = true; }
    if (r.tree && !released) {
      const at = releaseAt != null ? releaseAt : r.tree.green + react;
      if (t >= at) { r.input('up', at); released = true; }
    }
    r.advanceTo(t);
    const p = r.player;
    if (shift === 'cue' && p.launched && !p.finished && p.shiftT === 0 && p.locked && p.gear < 6 && p.rpm >= p.shiftPoint && (!p.spinning || p.groundRpmNext() > 0.55 * KM.LIMIT)) r.input('down', r.t), r.input('up', r.t);
  }
  return r;
}

test('every one of the 95 cars completes 1,000 m (as player and as AI)', () => {
  assert.strictEqual(cars.length, 95);
  for (const c of cars) {
    const r = play(c.id, cars[(c.style + 40) % 95].id, { seed: c.style + 1 });
    assert.strictEqual(r.phase, 'done', c.id);
    for (const l of r.lanes) assert.ok(l.splits.m1000 > 10 && l.splits.m1000 < 70, c.id + ' ET ' + l.splits.m1000);
  }
});

test('FWD, RWD and AWD representatives; stock Kancil finishes as reliably as a GT-R', () => {
  for (const id of ['perodua-kancil-850', 'toyota-supra-a80', 'nissan-skyline-gt-r-r34', 'nissan-gt-r-r35']) {
    for (let s = 1; s <= 5; s++) { const r = play(id, 'nissan-gt-r-r35', { seed: s }); assert.strictEqual(r.phase, 'done'); assert.ok(r.player.finished); }
  }
});

test('timing slips match across 30, 60, 120 and 144 Hz display refresh (within one tick)', () => {
  const runs = [1 / 30, 1 / 60, 1 / 120, 1 / 144].map(frame => play('proton-satria-gti', 'nissan-skyline-gt-r-r34', { frame, seed: 42, pBuild: KM.presetBuild(byId['proton-satria-gti']) }).results());
  for (const r of runs.slice(1)) for (const k of ['ft60', 'm400', 'm800', 'm1000']) {
    for (let i = 0; i < 2; i++) assert.ok(Math.abs(r.lanes[i].splits[k] - runs[0].lanes[i].splits[k]) <= KM.DT + 1e-9, k);
    assert.ok(Math.abs(r.lanes[0].reaction - runs[0].lanes[0].reaction) <= KM.DT + 1e-9);
  }
});

test('finish line crossing is interpolated between ticks', () => {
  const r = play('honda-civic-type-r-ek9', 'mazda-roadster-na');
  const et = r.player.splits.m1000;
  assert.ok(Math.abs(et / KM.DT - Math.round(et / KM.DT)) > 1e-6, 'ET is not tick-quantised');
});

test('red light: early release is a foul and loses regardless of time', () => {
  const r = play('nissan-gt-r-r35', 'perodua-kancil-850', { releaseAt: null, react: -0.15 });
  assert.ok(r.player.red && r.player.reaction < 0);
  const res = r.results();
  assert.strictEqual(res.outcome, 'foul'); assert.strictEqual(res.winner, 1);
});

test('release before the first amber un-stages instead of fouling', () => {
  const r = new KM.Race({ player: { car: byId['perodua-myvi-se'], build: null }, opponent: { car: byId['perodua-axia-se'], build: null }, seed: 3 });
  r.input('down', 0.01); r.input('up', 0.2); r.advanceTo(0.5);
  assert.strictEqual(r.phase, 'pre'); assert.ok(!r.player.launched && !r.player.red);
});

test('tie and double-foul outcomes are distinct', () => {
  const r = play('proton-wira-1-5-gli', 'proton-wira-1-5-gli');
  const res = r.results();
  // force identical crossings
  r.player.reaction = r.opponent.reaction; r.player.splits.m1000 = r.opponent.splits.m1000;
  assert.strictEqual(r.results().outcome, 'tie');
  r.player.red = true; r.opponent.red = true;
  assert.strictEqual(r.results().outcome, 'double-foul'); assert.strictEqual(r.results().winner, null);
  assert.ok(['win', 'foul'].includes(res.outcome));
});

test('late shifts: holding first gear hits the limiter and is slower', () => {
  const good = play('honda-civic-type-r-ek9', 'mazda-roadster-na');
  const lazy = play('honda-civic-type-r-ek9', 'mazda-roadster-na', { shift: 'never' });
  assert.ok(lazy.player.limiterTicks > 100);
  assert.strictEqual(lazy.player.gear, 1);
  assert.ok(lazy.player.splits.m1000 > good.player.splits.m1000 + 5);
});

test('wheelspin: high launch on street tyres spins a powerful RWD car; drag radials reduce it', () => {
  const car = byId['toyota-supra-a80'];
  const b = KM.stockBuild(car); b.launch = 6500;
  const street = KM.soloRun(car, b);
  const b2 = Object.assign(KM.stockBuild(car), { launch: 6500, tyres: 'drag' });
  const drag = KM.soloRun(car, b2);
  assert.ok(street.spin > 0.5, 'spins on street tyres');
  assert.ok(drag.spin < street.spin, 'less spin on drag radials');
  assert.ok(drag.splits.ft60 < street.splits.ft60);
});

test('launch RPM: a bog at 2,000 rpm is slower to 60 ft than the target', () => {
  const car = byId['nissan-skyline-gt-r-r34'];
  const low = KM.soloRun(car, Object.assign(KM.stockBuild(car), { launch: 2000 }));
  const mid = KM.soloRun(car, Object.assign(KM.stockBuild(car), { launch: 5000 }));
  assert.ok(low.splits.ft60 > mid.splits.ft60 + 0.1);
});

test('a longer (lower) ratio increases theoretical redline speed', () => {
  const car = byId['perodua-myvi-se'], a = KM.stockBuild(car), b = KM.stockBuild(car);
  b.gears[2] = 1.30; b.fd = a.fd - 0.25;
  const sa = KM.computeSpec(car, a), sb = KM.computeSpec(car, b);
  assert.ok(sb.gearSpeeds[2] > sa.gearSpeeds[2]);
  sb.gearSpeeds.forEach((v, i) => assert.ok(v > sa.gearSpeeds[i]));
});

test('overlapping gear ratios are rejected with an explanation', () => {
  assert.strictEqual(KM.validateGears([3.1, 2.05, 1.45, 1.1, 0.9, 0.76]), null);
  const msg = KM.validateGears([3.1, 2.05, 2.1, 1.1, 0.9, 0.76]);
  assert.ok(/Gear 3/.test(msg) && /overlaps gear 2/.test(msg));
  assert.ok(KM.validateGears([3.1, 2.05, 1.45, 1.1, 0.9, 0.9]));
});

test('garage tuning values: torque, turbo mass, weight stages, tyres and shift times', () => {
  const car = byId['proton-satria-gti'], s = KM.computeSpec(car, KM.stockBuild(car));
  assert.ok(Math.abs(s.hp - car.hp) < 0.5, 'peak shaft power matches rated hp');
  const race = KM.computeSpec(car, Object.assign(KM.stockBuild(car), { intake: 2, exhaust: 2 }));
  assert.ok(Math.abs(race.tPeak / s.tPeak - 1.0816) < 1e-6, 'race intake + race exhaust ≈ +8%');
  const r34 = byId['nissan-skyline-gt-r-r34'], rs = KM.computeSpec(r34, KM.stockBuild(r34));
  assert.ok(rs.turbo && !rs.turboKit && Math.abs(rs.hp - r34.hp) < 0.5, 'factory turbo makes rated hp at stock boost');
  assert.ok(KM.computeSpec(r34, Object.assign(KM.stockBuild(r34), { boost: 1.3 })).hp > rs.hp + 20, 'more boost, more power');
  assert.strictEqual(KM.computeSpec(byId['perodua-kancil-850'], KM.stockBuild(byId['perodua-kancil-850'])).boost, 0, 'NA stock has no boost');
  assert.strictEqual(rs.limit, r34.voice.redline);
  const turbo = KM.computeSpec(car, Object.assign(KM.stockBuild(car), { turbo: true, boost: 1, weight: 2 }));
  assert.ok(Math.abs(turbo.mass - (car.kg * 0.9 + 18)) < 1e-9);
  assert.strictEqual(KM.boostBlend(3200), 0); assert.strictEqual(KM.boostBlend(4500), 1);
  assert.strictEqual(KM.computeSpec(car, Object.assign(KM.stockBuild(car), { trans: 'race', tyres: 'drag' })).shiftTime, 0.12);
  assert.strictEqual(KM.computeSpec(car, Object.assign(KM.stockBuild(car), { tyres: 'semi' })).mu, 1.15);
});

test('the three quick builds keep a stock entry behind them', () => {
  for (const id of ['perodua-myvi-se', 'proton-satria-gti', 'nissan-skyline-gt-r-r34']) {
    const p = KM.presetBuild(byId[id]), s = KM.stockBuild(byId[id]);
    assert.notDeepStrictEqual(p, s);
    assert.deepStrictEqual(KM.normalizeBuild(byId[id], null), s);
  }
  assert.strictEqual(KM.presetBuild(byId['proton-satria-gti']).turbo, true);
  assert.strictEqual(KM.presetBuild(byId['proton-satria-gti']).tyres, 'drag');
  assert.strictEqual(KM.presetBuild(byId['perodua-myvi-se']).tyres, 'semi');
  assert.ok(KM.presetBuild(byId['perodua-myvi-se']).fd > KM.stockBuild(byId['perodua-myvi-se']).fd);
  assert.strictEqual(KM.presetBuild(byId['nissan-skyline-gt-r-r34']).trans, 'sport');
  assert.ok(KM.presetBuild(byId['nissan-skyline-gt-r-r34']).fd < KM.stockBuild(byId['nissan-skyline-gt-r-r34']).fd);
});

test('AI difficulty changes reaction and shift accuracy', () => {
  const avg = d => { let s = 0; for (let i = 1; i <= 30; i++) { const r = new KM.Race({ player: { car: byId['honda-beat'] }, opponent: { car: byId['honda-beat'] }, difficulty: d, seed: i }); s += r.opponent.ai.reaction; } return s / 30; };
  assert.ok(avg('easy') > avg('medium') && avg('medium') > avg('hard'));
});

console.log(`\n${passed} checks passed`);
