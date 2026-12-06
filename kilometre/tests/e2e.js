// Browser run-through: node tests/e2e.js [outDir]. Plays a full race with the keyboard and checks for errors.
const { chromium } = require('playwright');
const path = require('path');
const out = process.argv[2] || path.join(__dirname, 'out');
(async () => {
  require('fs').mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  const errors = [];
  page.on('pageerror', e => errors.push(String(e)));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  const srv = await require('./serve')(); await page.goto(srv.url);
  await page.waitForTimeout(400);
  await page.screenshot({ path: path.join(out, 'race-pre.png') });
  await page.keyboard.down('Space');
  await page.waitForFunction(() => __km.race.tree && __km.race.t > __km.race.tree.amber[2]);
  await page.screenshot({ path: path.join(out, 'race-tree.png') });
  await page.waitForFunction(() => __km.race.t >= __km.race.tree.green + 0.18);
  await page.keyboard.up('Space');
  let shots = 0;
  for (let i = 0; i < 4000; i++) {
    const s = await page.evaluate(() => { const p = __km.race.player; return { phase: __km.race.phase, fin: p.finished, rpm: p.rpm, sp: p.shiftPoint, shiftT: p.shiftT, x: p.x }; });
    if (s.phase === 'done') break;
    if (!s.fin && s.sp && s.rpm >= s.sp && s.shiftT === 0) { await page.keyboard.down('Space'); await page.keyboard.up('Space'); }
    if (shots === 0 && s.x > 60) { await page.screenshot({ path: path.join(out, 'race-run.png') }); shots++; }
    if (shots === 1 && s.x > 985) { await page.screenshot({ path: path.join(out, 'race-finish.png') }); shots++; }
    if (s.fin && !(await page.locator('#skipBtn').isDisabled())) await page.click('#skipBtn');
    await page.waitForTimeout(16);
  }
  await page.waitForFunction(() => document.getElementById('race-view').dataset.screen === 'photo', null, { timeout: 5000 });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: path.join(out, 'race-photo-finish.png') });
  await page.click('#toResults');
  await page.screenshot({ path: path.join(out, 'race-results.png') });
  const res = await page.evaluate(() => { const r = __km.race.results(); return { outcome: r.outcome, winner: r.winner, lanes: r.lanes.map(l => ({ car: l.car.id, rt: l.reaction, et: l.et, sp: l.finishSpeed, red: l.red })) }; });
  console.log(JSON.stringify(res));
  await page.click('#garageBtn');
  await page.waitForTimeout(300);
  await page.screenshot({ path: path.join(out, 'garage.png'), fullPage: true });
  console.log(errors.length ? 'ERRORS:\n' + errors.join('\n') : 'no console errors');
  await browser.close(); srv.close();
  process.exit(errors.length ? 1 : 0);
})();
