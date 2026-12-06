// Browser ship checks: node tests/ui.js [outDir]   (needs Playwright + Chromium)
const { chromium, devices } = require('playwright');
const path = require('path'), assert = require('assert');
const serve = require('./serve');
const out = process.argv[2] || path.join(__dirname, 'out');
const NAMED = {
  kancil: 'perodua-kancil-850', satria: 'proton-satria-gti', r34: 'nissan-skyline-gt-r-r34', rx7: 'mazda-rx-7-spirit-r-fd'
};
(async () => {
  require('fs').mkdirSync(out, { recursive: true });
  const srv = await serve(), url = srv.url;
  const browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
  const errors = [];
  const watch = p => { p.on('pageerror', e => errors.push(String(e))); p.on('console', m => m.type() === 'error' && errors.push(m.text())); };
  const ok = (name) => console.log('ok -', name);

  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await ctx.newPage(); watch(page);
  await page.goto(url);
  const setVal = (sel, v) => page.$eval(sel, (el, v) => { el.value = v; el.dispatchEvent(new Event('input', { bubbles: true })); el.dispatchEvent(new Event('change', { bubbles: true })); }, v);
  const pick = async id => { await page.fill('#gSearch', ''); await page.evaluate(id => { const c = KM_CARS.find(c => c.id === id); document.getElementById('gSearch').value = c.model; document.getElementById('gSearch').dispatchEvent(new Event('input')); }, id); await page.locator('#gList button:not([hidden])').first().click(); };

  // ---- garage: four named builds, saved per car
  await page.click('.nav[data-view=garage]:visible');
  // stock Kancil 850: performance stays stock, only a cosmetic change (paint + rims) is saved
  await pick(NAMED.kancil);
  await page.uncheck('input[name=factoryPaint]'); await setVal('input[name=paint]', '#22aa44'); await page.selectOption('select[name=rim]', 'disc');
  await page.click('#gSave');
  // tuned Satria GTi: quick build, then a bigger turbo and race exhaust
  await pick(NAMED.satria);
  await page.click('#gPreset'); await setVal('input[name=boost]', '1.3'); await page.check('input[name=exhaust][value="2"]');
  await page.click('#gSave');
  // R34: shorter final drive (changes the shift speeds in the gear table)
  await pick(NAMED.r34);
  const shiftBefore = await page.textContent('#gGears tbody tr:nth-child(1) td:nth-child(5)');
  await setVal('input[name=fd]', '4.3');
  const shiftAfter = await page.textContent('#gGears tbody tr:nth-child(1) td:nth-child(5)');
  assert.notStrictEqual(shiftAfter, shiftBefore, 'final drive changes shift speed'); ok('shorter final drive changes the shift-point speed: ' + shiftBefore + ' → ' + shiftAfter);
  await page.click('#gSave');
  // RX-7 FD: rotary, factory twin turbo, more boost, stripe + wing
  await pick(NAMED.rx7);
  assert.ok(await page.isDisabled('input[name=turbo]'), 'factory turbo cannot be removed');
  await setVal('input[name=boost]', '1.1'); await page.check('input[name=stripe]'); await page.check('input[name=wing]');
  await page.click('#gSave');
  // overlapping ratios are rejected inline
  await page.fill('#gGears tbody tr:nth-child(3) input', '2.50');
  await page.locator('#gGears tbody tr:nth-child(3) input').dispatchEvent('input');
  assert.ok(await page.isVisible('#gearErr')); assert.ok(await page.isDisabled('#gSave'));
  await page.click('#gDiscard'); ok('overlapping ratios rejected');
  const saved = await page.evaluate(() => JSON.parse(localStorage.getItem('kilometre.builds.v1')));

  // ---- reload: every build is still there, and the garage shows it
  await page.reload(); await page.waitForTimeout(300);
  const after = await page.evaluate(() => JSON.parse(localStorage.getItem('kilometre.builds.v1')));
  for (const id of Object.values(NAMED)) assert.deepStrictEqual(after[id], saved[id], id + ' build survives reload');
  assert.strictEqual(after[NAMED.kancil].look.paint, '#22aa44'); assert.strictEqual(after[NAMED.kancil].turbo, false); assert.strictEqual(after[NAMED.kancil].tyres, 'street');
  assert.strictEqual(after[NAMED.satria].boost, 1.3); assert.strictEqual(after[NAMED.satria].exhaust, 2);
  assert.strictEqual(after[NAMED.r34].fd, 4.3); assert.strictEqual(after[NAMED.rx7].boost, 1.1); assert.ok(after[NAMED.rx7].look.stripe);
  await page.click('.nav[data-view=garage]:visible'); await pick(NAMED.satria);
  assert.strictEqual(await page.$eval('input[name=boost]', e => e.value), '1.3'); assert.strictEqual(await page.textContent('#gStatus'), 'Saved build');
  await page.screenshot({ path: path.join(out, 'garage-satria.png') });
  ok('four named builds survive reload and repopulate the garage');

  // ---- race each named car to the slip; check sprite, paint, voice and telemetry
  for (const [name, id] of Object.entries(NAMED)) {
    await page.evaluate(([id, opp]) => { __km.settings.player = id; __km.settings.opponent = opp; __km.settings.autoShift = true; __km.showView('race'); __km.newRace(); }, [id, name === 'r34' ? NAMED.rx7 : NAMED.r34]);
    await page.waitForFunction(() => __km.art.p && __km.art.o && __km.voices.p && __km.voices.o, null, { timeout: 8000 });
    await page.keyboard.down('Space');
    await page.waitForFunction(() => __km.race.tree && __km.race.t >= __km.race.tree.green + 0.15, null, { timeout: 15000 });
    await page.keyboard.up('Space');
    await page.waitForTimeout(1500);
    const live = await page.evaluate(() => ({ last: __km.voices.p.last, opp: __km.voices.o.last, profile: __km.voices.p.profile, oProfile: __km.voices.o.profile, levels: [__km.voices.p.level, __km.voices.o.level], ctx: KMAudio.ctx.state, turbo: __km.race.player.spec.turbo, recol: __km.art.p.out.recoloured, limit: __km.race.player.spec.limit }));
    assert.strictEqual(live.profile, id); assert.ok(live.oProfile !== id || name === 'r34');
    assert.ok(live.levels[1] < live.levels[0], 'opponent voice is quieter');
    assert.ok(live.last.rpm > 1500 && live.last.throttle >= 0 && live.last.speedKmh > 5, name + ' telemetry flowing');
    if (!live.turbo) assert.strictEqual(live.last.boostBar, 0, 'NA car sends no boost');
    await page.screenshot({ path: path.join(out, `race-${name}.png`) });
    await page.evaluate(() => __km.finishNow());
    // photo finish: replay with the 1,000 m beam, play/pause, scrubber, 0.5x and a Results button
    await page.waitForFunction(() => document.getElementById('race-view').dataset.screen === 'photo', null, { timeout: 5000 });
    assert.ok(await page.isVisible('#playBtn') && await page.isVisible('#scrub') && await page.isVisible('#toResults'));
    assert.strictEqual(await page.textContent('#rateBtn'), '0.5×');
    await page.click('#jumps button'); await page.waitForTimeout(150);
    assert.ok(await page.evaluate(() => document.getElementById('scene').classList.contains('crossing')), name + ' crossing frame highlighted');
    await page.screenshot({ path: path.join(out, `photo-${name}.png`) });
    await page.click('#toResults');
    const slip = await page.evaluate(() => { const r = __km.race.results(); return { outcome: r.outcome, et: r.lanes[0].et, rt: r.lanes[0].reaction, sp: r.lanes[0].finishSpeed, text: document.getElementById('resultCards').textContent, cards: document.querySelectorAll('#resultCards .rcard').length }; });
    assert.ok(slip.et > 10 && slip.et < 70 && slip.sp > 80 && slip.cards === 2 && /1,000 m \(ET\)/i.test(slip.text) && /400 m/i.test(slip.text) && /Trap speed/i.test(slip.text), name + ' results');
    assert.ok(await page.isVisible('#rematchBtn') && await page.isVisible('#garageBtn'));
    await page.screenshot({ path: path.join(out, `results-${name}.png`) });
    ok(`${name}: finished ET ${slip.et.toFixed(3)} s, RT ${slip.rt.toFixed(3)}, ${slip.sp.toFixed(1)} km/h, ${live.limit} rpm limit, voice ${live.profile}${live.turbo ? ' (boost ' + live.last.boostBar.toFixed(2) + ')' : ' (NA, no boost)'}`);
  }

  // ---- paint carried into the race: sample the player's composite at the door
  await page.evaluate(id => { __km.settings.player = id; __km.newRace(); }, NAMED.kancil);
  await page.waitForFunction(() => __km.art.p);
  const door = await page.evaluate(() => { const o = __km.art.p.out, M = o.meta, c = o.body.getContext('2d'); const x = Math.round(o.padX + (M.wheels[0][0] + M.wheels[1][0]) / 2), y = Math.round(o.padT + M.belt + (M.wheels[0][1] - M.belt) * 0.45); return Array.from(c.getImageData(x - 3, y - 3, 6, 6).data).filter((_, i) => i % 4 < 3).reduce((a, v, i) => (a[i % 3] += v / 36, a), [0, 0, 0]); });
  assert.ok(door[1] > door[0] + 25 && door[1] > door[2] + 15, 'green paint on the race sprite: ' + door.map(Math.round));
  ok('garage paint carried into the race sprite (door RGB ' + door.map(Math.round).join(',') + ')');

  // ---- engine voices: each named car renders a distinct spectrum; lift under boost dumps the turbo
  const spectra = await page.evaluate(async ids => {
    const feats = {};
    const render = async (id, steps) => {
      const ac = new OfflineAudioContext(1, 48000 * 1.2, 48000);
      await ac.audioWorklet.addModule('audio/worklet.js');
      const n = new AudioWorkletNode(ac, 'drag-motor', { numberOfInputs: 0, outputChannelCount: [1], processorOptions: { profile: id } });
      n.connect(ac.destination);
      for (const [t, msg] of steps) ac.suspend(t).then(() => { n.port.postMessage(msg); ac.resume(); });
      return (await ac.startRendering()).getChannelData(0);
    };
    const band = (x, from) => { // energy in 24 log bands of a 4096 DFT window
      const N = 4096, out = new Array(24).fill(0);
      for (let k = 1; k < N / 2; k += 2) { let re = 0, im = 0; for (let i = 0; i < N; i += 2) { const w = 0.5 - 0.5 * Math.cos(2 * Math.PI * i / N), v = x[from + i] * w; re += v * Math.cos(2 * Math.PI * k * i / N); im -= v * Math.sin(2 * Math.PI * k * i / N); } const f = k * 48000 / N, b = Math.min(23, Math.max(0, Math.floor(Math.log2(f / 40) * 3))); out[b] += re * re + im * im; }
      const tot = out.reduce((a, b) => a + b, 0) || 1; return out.map(v => v / tot);
    };
    for (const id of ids) {
      const x = await render(id, [[0.0, { rpm: 5000, throttle: 1, boostBar: 0, speedKmh: 80, slip: 0 }]]);
      feats[id] = band(x, 48000 * 0.6);
    }
    // turbo: boosted, then lift (throttle drop with boost) vs same rpm without boost
    const hi = x => { let e = 0; for (let i = 1; i < x.length; i++) { const d = x[i] - x[i - 1]; e += d * d; } return e; };
    const lift = await render('mazda-rx-7-spirit-r-fd', [[0.0, { rpm: 6000, throttle: 1, boostBar: 0.9, speedKmh: 100, slip: 0 }], [0.6, { rpm: 6000, throttle: 0, boostBar: 0.9 }]]);
    const na = await render('mazda-rx-7-spirit-r-fd', [[0.0, { rpm: 6000, throttle: 1, boostBar: 0, speedKmh: 100, slip: 0 }], [0.6, { rpm: 6000, throttle: 0, boostBar: 0 }]]);
    return { feats, liftHi: hi(lift.subarray(48000 * 0.61, 48000 * 0.8)), naHi: hi(na.subarray(48000 * 0.61, 48000 * 0.8)) };
  }, Object.values(NAMED));
  const ids = Object.values(NAMED), dist = (a, b) => Math.sqrt(a.reduce((s, v, i) => s + (Math.sqrt(v) - Math.sqrt(b[i])) ** 2, 0));
  const pairs = [];
  for (let i = 0; i < 4; i++) for (let j = i + 1; j < 4; j++) { const d = dist(spectra.feats[ids[i]], spectra.feats[ids[j]]); pairs.push(d.toFixed(3)); assert.ok(d > 0.08, `${ids[i]} vs ${ids[j]} voices too similar (${d})`); }
  assert.ok(spectra.liftHi > spectra.naHi * 1.3, 'turbo release on lift under boost');
  ok('four voices are spectrally distinct (pairwise distances ' + pairs.join(', ') + '); lifting under boost plays the turbo release (' + (spectra.liftHi / spectra.naHi).toFixed(1) + '× hiss)');

  // ---- volume and mute persist
  await page.evaluate(() => __km.newRace());
  await page.click('#settingsBtn');
  await page.check('#mute'); await setVal('#volume', '35'); await page.click('#closeSettings');
  await page.reload(); await page.waitForTimeout(300);
  const st = await page.evaluate(() => JSON.parse(localStorage.getItem('kilometre.settings.v1')));
  assert.ok(st.muted && Math.abs(st.volume - 0.35) < 1e-9 && (await page.isChecked('#mute')));
  await page.click('#settingsBtn'); await page.uncheck('#mute'); await page.click('#closeSettings');
  ok('mute and volume persist');

  // ---- pause on tab switch, resume, restart
  await page.evaluate(() => document.activeElement.blur());
  await page.keyboard.down('Space');
  await page.waitForFunction(() => __km.race.tree && __km.race.t > __km.race.tree.amber[1]);
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { value: true, configurable: true }); document.dispatchEvent(new Event('visibilitychange')); });
  const t1 = await page.evaluate(() => __km.race.t);
  await page.waitForTimeout(600);
  assert.strictEqual(await page.evaluate(() => __km.race.t), t1, 'sim frozen while paused');
  assert.ok(await page.evaluate(() => !__km.race.player.held && !__km.race.player.launched), 'hold cancelled, no false launch');
  assert.strictEqual(await page.evaluate(() => KMAudio.ctx.state), 'suspended', 'audio suspended while paused');
  await page.keyboard.up('Space');
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { value: false, configurable: true }); });
  await page.keyboard.press('KeyP');
  await page.waitForTimeout(200);
  assert.ok(await page.evaluate(() => __km.race.t) > t1, 'resumed');
  await page.keyboard.press('KeyR');
  assert.strictEqual(await page.evaluate(() => __km.race.phase), 'pre');
  ok('pause freezes sim + audio, cancels a held launch; resume; restart');

  // ---- touch: portrait and landscape phones, hold the action button, release on green, tap to shift
  for (const [name, dev] of [['portrait', devices['iPhone 13']], ['landscape', devices['iPhone 13 landscape']]]) {
    const c = await browser.newContext({ ...dev });
    const p = await c.newPage(); watch(p);
    await p.goto(url); await p.waitForTimeout(500);
    if (name === 'portrait') { assert.ok(await p.isVisible('#rotateHint'), 'portrait phones get the landscape prompt'); await p.click('#rotateDismiss'); }
    else assert.ok(!(await p.isVisible('#rotateHint')));
    const box = await p.locator('#action').boundingBox();
    assert.ok(box.height >= 48, name + ' action target ≥ 48px: ' + box.height);
    assert.ok(box.y + box.height <= dev.viewport.height + 1, name + ' action visible without scrolling');
    for (const sel of ['#gear', '#rpm', '#cue']) { const bb = await p.locator(sel).boundingBox(); assert.ok(bb && bb.y >= 0 && bb.y + bb.height <= dev.viewport.height + 1, `${name}: ${sel} on screen`); }
    const gearPx = await p.$eval('#gear', e => parseFloat(getComputedStyle(e).fontSize));
    assert.ok(gearPx >= 28, name + ' gear number readable: ' + gearPx);
    const cx = box.x + box.width / 2, cy = box.y + box.height / 2;
    const cdp = await c.newCDPSession(p);
    const touch = (type) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: type === 'touchEnd' ? [] : [{ x: cx, y: cy }] });
    await touch('touchStart');
    await p.waitForFunction(() => __km.race.tree && __km.race.t >= __km.race.tree.green + 0.2);
    await p.screenshot({ path: path.join(out, `touch-${name}-green.png`) });
    await touch('touchEnd');
    await p.waitForFunction(() => __km.race.player.launched);
    assert.ok(!(await p.evaluate(() => __km.race.player.red)));
    for (let i = 0; i < 3; i++) { await p.waitForFunction(() => { const l = __km.race.player; return l.shiftPoint && l.rpm >= l.shiftPoint - 50 && l.shiftT === 0; }, null, { timeout: 15000 }); await touch('touchStart'); await touch('touchEnd'); await p.waitForTimeout(50); }
    assert.ok((await p.evaluate(() => __km.race.player.gear)) >= 4, name + ' shifted by tap');
    await p.screenshot({ path: path.join(out, `touch-${name}-run.png`) });
    await c.close();
    ok(name + ' touch: stage, launch on green, tap-to-shift; RPM, gear and cue on screen');
  }
  await browser.close(); srv.close();
  console.log(errors.length ? 'ERRORS:\n' + errors.join('\n') : 'ui checks passed, no console errors');
  process.exit(errors.length ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
