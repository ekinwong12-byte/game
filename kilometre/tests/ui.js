// Browser ship checks: node tests/ui.js [outDir]
const { chromium, devices } = require('playwright');
const path = require('path'), assert = require('assert');
const out = process.argv[2] || path.join(__dirname, 'out');
const url = 'file://' + path.join(__dirname, '..', 'index.html');
(async () => {
  require('fs').mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const errors = [];
  const watch = p => { p.on('pageerror', e => errors.push(String(e))); p.on('console', m => m.type() === 'error' && errors.push(m.text())); };

  // ---- persistence: two cars, different paint + tuning, survive reload; resetting one keeps the other
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await ctx.newPage(); watch(page);
  await page.goto(url);
  await page.click('.nav[data-view=garage]');
  const tune = async (search, paint, fd) => {
    await page.fill('#gSearch', search);
    await page.locator('#gList button:not([hidden])').first().click();
    await page.$eval('input[name=paint]', (el, v) => { el.value = v; el.dispatchEvent(new Event('input', { bubbles: true })); }, paint);
    await page.$eval('input[name=fd]', (el, v) => { el.value = v; el.dispatchEvent(new Event('input', { bubbles: true })); }, fd);
    await page.check('input[name=tyres][value=semi]');
    await page.click('#gSave');
  };
  await tune('Kancil', '#22aa44', '4.6');
  await tune('Evolution IX', '#3355ee', '3.3');
  // overlapping ratios are rejected inline
  await page.fill('#gGears tbody tr:nth-child(3) input', '2.50');
  await page.locator('#gGears tbody tr:nth-child(3) input').dispatchEvent('input');
  assert.ok(await page.isVisible('#gearErr')); assert.ok(await page.isDisabled('#gSave'));
  await page.click('#gDiscard');
  await page.reload();
  const b = await page.evaluate(() => JSON.parse(localStorage.getItem('kilometre.builds.v1')));
  assert.strictEqual(b['perodua-kancil-850'].look.paint, '#22aa44'); assert.strictEqual(b['perodua-kancil-850'].fd, 4.6);
  assert.strictEqual(b['mitsubishi-lancer-evolution-ix'].look.paint, '#3355ee'); assert.strictEqual(b['mitsubishi-lancer-evolution-ix'].fd, 3.3);
  await page.click('.nav[data-view=garage]');
  await page.fill('#gSearch', 'Kancil'); await page.locator('#gList button:not([hidden])').first().click();
  await page.click('#gStock'); await page.click('#gSave');
  const b2 = await page.evaluate(() => JSON.parse(localStorage.getItem('kilometre.builds.v1')));
  assert.ok(!b2['perodua-kancil-850'], 'Kancil reset'); assert.strictEqual(b2['mitsubishi-lancer-evolution-ix'].look.paint, '#3355ee');
  // race carries the look: Evo as player
  await page.fill('#gSearch', 'Evolution IX'); await page.locator('#gList button:not([hidden])').first().click();
  await page.click('#gRace');
  await page.waitForTimeout(300);
  const paintInRace = await page.$eval('#playerCar svg', s => s.outerHTML.includes('#3355ee'));
  assert.ok(paintInRace, 'garage paint carried into race');
  // two copies of one car get unique defs ids
  await page.selectOption('#oCar', 'mitsubishi-lancer-evolution-ix');
  await page.waitForTimeout(200);
  const ids = await page.$$eval('#sceneSvg [id]', els => els.map(e => e.id));
  assert.strictEqual(new Set(ids).size, ids.length, 'unique SVG ids');
  await page.screenshot({ path: path.join(out, 'same-car.png') });

  // ---- pause on tab switch, resume, restart after finish
  await page.keyboard.down('Space');
  await page.waitForFunction(() => __km.race.tree && __km.race.t > __km.race.tree.amber[1]);
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { value: true, configurable: true }); document.dispatchEvent(new Event('visibilitychange')); });
  const t1 = await page.evaluate(() => __km.race.t);
  await page.waitForTimeout(600);
  assert.strictEqual(await page.evaluate(() => __km.race.t), t1, 'sim frozen while paused');
  assert.ok(await page.evaluate(() => !__km.race.player.held && !__km.race.player.launched), 'hold cancelled, no false launch');
  await page.keyboard.up('Space');
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { value: false, configurable: true }); });
  await page.keyboard.press('KeyP');
  await page.waitForTimeout(200);
  assert.ok(await page.evaluate(() => __km.race.t) > t1, 'resumed');
  await page.keyboard.press('KeyR');
  assert.strictEqual(await page.evaluate(() => __km.race.phase), 'pre');

  // ---- touch: portrait and landscape phones, hold the action button, release on green
  for (const [name, dev] of [['portrait', devices['iPhone 13']], ['landscape', devices['iPhone 13 landscape']]]) {
    const c = await browser.newContext({ ...dev });
    const p = await c.newPage(); watch(p);
    await p.goto(url); await p.waitForTimeout(300);
    const box = await p.locator('#action').boundingBox();
    assert.ok(box.height >= 48, name + ' action target ≥ 48px: ' + box.height);
    assert.ok(box.y + box.height <= dev.viewport.height + 1, name + ' action visible without scrolling');
    await p.screenshot({ path: path.join(out, `touch-${name}-pre.png`) });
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
  }
  await browser.close();
  console.log(errors.length ? 'ERRORS:\n' + errors.join('\n') : 'ui checks passed, no console errors');
  process.exit(errors.length ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
