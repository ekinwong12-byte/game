/* Kilometre — UI, scene, HUD and garage. Physics lives in sim.js (window.KM). */
(function () {
  'use strict';
  const KM = window.KM, CARS = window.KM_CARS;
  const byId = Object.fromEntries(CARS.map(c => [c.id, c]));
  const $ = id => document.getElementById(id);
  const SVGNS = 'http://www.w3.org/2000/svg';
  const ORANGE = '#ff743b', MINT = '#8ce4d0';
  const fmtInt = n => Math.round(n).toLocaleString('en-US');
  const fmt = (n, d) => n == null || !isFinite(n) ? '—' : n.toFixed(d);
  const clone = o => JSON.parse(JSON.stringify(o));
  const carName = c => c.make + ' ' + c.model;

  /* =========================================================
     Persistence: one saved build per car, keyed by roster id
     ========================================================= */
  const STORE = 'kilometre.builds.v1', SETTINGS = 'kilometre.settings.v1';
  const storage = (() => { try { const k = '__km'; localStorage.setItem(k, k); localStorage.removeItem(k); return localStorage; } catch (e) { const m = {}; return { getItem: k => m[k] ?? null, setItem: (k, v) => { m[k] = String(v); }, removeItem: k => { delete m[k]; } }; } })();
  let builds;
  try { builds = JSON.parse(storage.getItem(STORE)); } catch (e) { builds = null; }
  if (!builds || typeof builds !== 'object') {
    builds = {};
    for (const id of Object.keys(KM.PRESETS)) if (byId[id]) builds[id] = KM.presetBuild(byId[id]);
    storage.setItem(STORE, JSON.stringify(builds));
  }
  for (const id of Object.keys(builds)) if (!byId[id]) delete builds[id];
  const saveBuilds = () => storage.setItem(STORE, JSON.stringify(builds));
  const installed = car => builds[car.id] ? KM.normalizeBuild(car, builds[car.id]) : KM.stockBuild(car);
  const isTuned = car => !!builds[car.id];

  let settings = { player: 'proton-satria-gti', opponent: 'nissan-skyline-gt-r-r34', difficulty: 'medium', autoShift: false, volume: 0.8, muted: false };
  try { Object.assign(settings, JSON.parse(storage.getItem(SETTINGS)) || {}); } catch (e) { /* defaults */ }
  if (!byId[settings.player]) settings.player = 'proton-satria-gti';
  if (!byId[settings.opponent]) settings.opponent = 'nissan-skyline-gt-r-r34';
  if (!(settings.volume >= 0 && settings.volume <= 1)) settings.volume = 0.8;
  settings.muted = !!settings.muted; delete settings.sound;
  const saveSettings = () => storage.setItem(SETTINGS, JSON.stringify(settings));

  /* =========================================================
     Car artwork: layered sprites (sprite.js) built from cars/ photos
     ========================================================= */
  const SP = window.KMSprite;
  const lookOf = (car, look) => Object.assign({}, look, { paint: look.paint || null });

  /* =========================================================
     Dials (geometry from the HUD prototype)
     ========================================================= */
  function makeDial(el, { max, step, label, color, redStart }) {
    const pt = (a, r) => { const t = a * Math.PI / 180; return [120 + Math.cos(t) * r, 101 + Math.sin(t) * r]; };
    const P = (a, r) => pt(a, r).map(n => n.toFixed(2)).join(' ');
    const ang = v => 155 + 230 * Math.min(max, Math.max(0, v)) / max;
    const arc = (s, e, r) => 'M' + P(ang(s), r) + ' A' + r + ' ' + r + ' 0 ' + (ang(e) - ang(s) > 180 ? 1 : 0) + ' 1 ' + P(ang(e), r);
    let marks = '';
    for (let n = 0; n <= max * 5 / step; n++) {
      const v = n * step / 5, major = n % 5 === 0;
      marks += `<path d="M${P(ang(v), major ? 70 : 76)} L${P(ang(v), 81)}" stroke="${v >= redStart ? ORANGE : '#82938e'}" stroke-width="${major ? 2 : 1}"/>`;
      if (major) { const [x, y] = pt(ang(v), 58); marks += `<text x="${x.toFixed(1)}" y="${(y + 3).toFixed(1)}">${v}</text>`; }
    }
    el.innerHTML = `<svg viewBox="0 0 240 153" role="img" aria-label="${label}"><g fill="none"><path d="${arc(0, max, 88)}" stroke="#36433e" stroke-width="4"/><path class="band" stroke="${ORANGE}" stroke-width="5" opacity=".35"/><path class="val" stroke="${color}" stroke-width="4"/></g><path class="marker" fill="${MINT}"/><g text-anchor="middle" fill="#c2cec7" font-family="monospace" font-size="10">${marks}</g><path class="needle" fill="${color}"/><circle cx="120" cy="101" r="5" fill="#dce4dc"/><g text-anchor="middle" font-family="monospace"><text class="read" x="120" y="130" font-size="24" font-weight="bold" fill="#f4f5eb">0</text><text x="120" y="146" font-size="9" letter-spacing="2" fill="#abbbb4">${label}</text></g></svg>`;
    const q = s => el.querySelector(s);
    const val = q('.val'), needle = q('.needle'), read = q('.read'), band = q('.band'), marker = q('.marker'), svg = q('svg');
    let lastRead = null, lastBand = null, lastMarker = null;
    return {
      set(v, readout) {
        val.setAttribute('d', arc(0, Math.max(0.001, v), 88));
        const a = ang(v);
        needle.setAttribute('d', `M${P(a - 85, 3)} L${P(a, 77)} L${P(a + 85, 3)}Z`);
        if (readout !== lastRead) { read.textContent = readout; svg.setAttribute('aria-label', label + ' ' + readout); lastRead = readout; }
      },
      band(from, to, lit) {
        const key = from + ':' + to + ':' + lit;
        if (key === lastBand) return; lastBand = key;
        if (from == null) { band.removeAttribute('d'); return; }
        band.setAttribute('d', arc(from, to, 94)); band.setAttribute('opacity', lit ? '1' : '.35');
      },
      marker(v) {
        if (v === lastMarker) return; lastMarker = v;
        if (v == null) { marker.removeAttribute('d'); return; }
        const a = ang(v); marker.setAttribute('d', `M${P(a, 84)} L${P(a - 4, 97)} L${P(a + 4, 97)}Z`);
      }
    };
  }

  /* =========================================================
     Scene
     ========================================================= */
  const NEAR = 85, FAR = 51, MID = 68, BARRIER = 40, TOWER = 28;  // pixels per metre per depth
  const NEAR_BASE = 266.75, FAR_BASE = 196.6;                    // tyre baseline y per lane
  const PLAYER_NOSE_X = 700;
  const skyline = Array.from({ length: 48 }, (_, i) => { const h = 9 + ((i * 37) % 33); return `<rect x="${i * 25}" y="${146 - h}" width="${10 + i % 17}" height="${h}" fill="#283b45"/><path d="M${i * 25 + 2} ${150 - h}h4" stroke="#e9ac77"/>`; }).join('');
  const hills = 'M0 135L95 110 175 119 238 96 320 113 404 105 491 84 595 108 681 91 794 107 897 88 1020 114 1111 90 1200 116V160H0Z';
  const stars = Array.from({ length: 26 }, (_, i) => `<circle cx="${(i * 197) % 1200}" cy="${8 + (i * 53) % 70}" r="${i % 3 ? 0.8 : 1.3}" fill="#dfe6f0" opacity="${0.3 + (i % 4) * 0.15}"/>`).join('');
  const tower = `<g><path d="M0 146V22" stroke="#1d2429" stroke-width="5"/><path d="M-6 146l6-40 6 40" fill="none" stroke="#1d2429" stroke-width="2"/><rect x="-20" y="10" width="40" height="13" fill="#20282d"/><g fill="#fff6d8">${[-15, -7, 1, 9].map(x => `<rect x="${x}" y="13" width="6" height="7"/>`).join('')}</g><path d="M-20 22L-150 146H150L20 22Z" fill="url(#cone)"/></g>`;
  const bulbs = (cx, lane) => `<g class="lane${lane}"><circle class="pre" cx="${cx}" cy="-112" r="4"/><circle class="stg" cx="${cx}" cy="-102" r="4"/><circle class="a0" cx="${cx}" cy="-88" r="6.5"/><circle class="a1" cx="${cx}" cy="-72" r="6.5"/><circle class="a2" cx="${cx}" cy="-56" r="6.5"/><circle class="gr" cx="${cx}" cy="-40" r="6.5"/><circle class="rd" cx="${cx}" cy="-24" r="6.5"/></g>`;

  const sceneMarkup = `<svg id="sceneSvg" viewBox="0 0 1200 288" role="img" aria-label="Side view of the drag strip"><defs>
<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#0f1628"/><stop offset=".45" stop-color="#253751"/><stop offset=".8" stop-color="#423d5c"/><stop offset="1" stop-color="#ba7772"/></linearGradient>
<linearGradient id="cone" x2="0" y2="1"><stop stop-color="#fff3cf" stop-opacity=".28"/><stop offset="1" stop-color="#fff3cf" stop-opacity="0"/></linearGradient>
<linearGradient id="track" x2="0" y2="1"><stop stop-color="#4a5254"/><stop offset=".5" stop-color="#394144"/><stop offset="1" stop-color="#30383a"/></linearGradient>
<pattern id="barrier" width="65" height="15" patternUnits="userSpaceOnUse"><rect width="65" height="15" fill="#c0c1ad"/><path d="M2 0v15" stroke="#666f69"/></pattern>
<pattern id="checker" width="8" height="8" patternUnits="userSpaceOnUse"><rect width="8" height="8" fill="#f2f2ea"/><rect width="4" height="4" fill="#15191b"/><rect x="4" y="4" width="4" height="4" fill="#15191b"/></pattern>
</defs>
<rect width="1200" height="162" fill="url(#sky)"/><g>${stars}</g><circle cx="925" cy="52" r="16" fill="#f5e6c8" opacity=".9"/>
<g id="hills"><path d="${hills}" fill="#3b3c50"/><path d="${hills}" fill="#3b3c50" transform="translate(1200 0)"/></g>
<g id="skyline"><g>${skyline}</g><g transform="translate(1200 0)">${skyline}</g></g>
<g id="towers">${tower.repeat(5)}</g>
<rect y="146" width="1200" height="142" fill="url(#track)"/>
<path d="M0 177h1200M0 279h1200" stroke="#737b79"/>
<path id="stripes" d="M-300 215h1800" stroke="#c9c7ac" stroke-width="3" stroke-dasharray="68 83"/>
<path id="ticks" d="M-300 284h1800" stroke="#5d6664" stroke-width="5" stroke-dasharray="20 65"/>
<rect id="barrierRect" y="145" width="1200" height="9" fill="url(#barrier)"/>
<g id="boards"></g>
<g id="lines"></g>
<g id="tree"><path d="M0 0V-118" stroke="#262d31" stroke-width="5"/><rect x="-21" y="-121" width="42" height="106" fill="#161c1f" stroke="#3a4448"/>${bulbs(-10, 1)}${bulbs(10, 0)}<path d="M-14 0h28" stroke="#262d31" stroke-width="4"/></g>
<g id="gantryBack"><path id="gFarLeg" stroke="#333f42" stroke-width="7"/><path id="gBeam" fill="#172020" stroke="#929888"/><text id="gText" text-anchor="middle" fill="#ffd3a7" font-family="monospace" letter-spacing="4" font-weight="bold" font-size="16">1,000 M  /  FINISH</text></g>
<g id="smokeFar"></g><g id="oppCar"></g>
<g id="smokeNear"></g><g id="playerCar"></g>
<g id="gantryFront"><path id="gNearLeg" stroke="#333f42" stroke-width="9"/></g>
</svg>`;

  let S = null; // scene element cache
  function buildScene() {
    $('sceneMount').innerHTML = sceneMarkup;
    const q = id => document.getElementById(id);
    S = { svg: q('sceneSvg'), hills: q('hills'), skyline: q('skyline'), towers: Array.from(q('towers').children), stripes: q('stripes'), ticks: q('ticks'), barrier: q('barrierRect'),
      boards: q('boards'), lines: q('lines'), tree: q('tree'), gFarLeg: q('gFarLeg'), gNearLeg: q('gNearLeg'), gBeam: q('gBeam'), gText: q('gText'),
      oppCar: q('oppCar'), gantryBack: q('gantryBack'), playerCar: q('playerCar'), smokeNear: q('smokeNear'), smokeFar: q('smokeFar') };
    // distance boards every 250 m
    S.boards.innerHTML = [250, 500, 750].map(d => `<g data-d="${d}"><rect x="-26" y="-34" width="52" height="22" fill="#172020" stroke="#929888"/><text x="0" y="-18" text-anchor="middle" fill="#ffd3a7" font-family="monospace" font-weight="bold" font-size="12">${d} m</text><path d="M0 -12V2" stroke="#4b5558" stroke-width="3"/></g>`).join('');
    // start & finish lines per lane
    S.lines.innerHTML = `<rect class="sN" y="216" width="6" height="63" fill="#f2f2ea"/><rect class="sF" y="178" width="4" height="36" fill="#f2f2ea"/><rect class="fN" y="216" width="16" height="63" fill="url(#checker)"/><rect class="fF" y="178" width="10" height="36" fill="url(#checker)"/>`;
    S.lineEls = { sN: S.lines.querySelector('.sN'), sF: S.lines.querySelector('.sF'), fN: S.lines.querySelector('.fN'), fF: S.lines.querySelector('.fF') };
    S.boardEls = Array.from(S.boards.children);
    S.bulb = lane => { const g = S.tree.querySelector('.lane' + lane); return ['pre', 'stg', 'a0', 'a1', 'a2', 'gr', 'rd'].reduce((o, k) => (o[k] = g.querySelector('.' + k), o), {}); };
    S.bulbs = [S.bulb(0), S.bulb(1)];
    // smoke pools
    S.smoke = [S.smokeNear, S.smokeFar].map(g => Array.from({ length: 26 }, () => { const c = document.createElementNS(SVGNS, 'circle'); c.setAttribute('fill', '#d9dbd5'); c.setAttribute('r', '0'); g.appendChild(c); return c; }));
    computeVisible();
  }
  let mountGen = 0;
  function mountCars() {
    const gen = ++mountGen, r = race;
    artP = artO = null; S.playerCar.textContent = ''; S.oppCar.textContent = '';
    Promise.all([SP.compose(r.player.spec.car, lookOf(r.player.spec.car, r.player.spec.build.look)), SP.compose(r.opponent.spec.car, lookOf(r.opponent.spec.car, r.opponent.spec.build.look))]).then(([a, b]) => {
      if (gen !== mountGen) return;
      artP = SP.mountSVG(S.playerCar, a); artP.pitch = 0;
      artO = SP.mountSVG(S.oppCar, b); artO.pitch = 0;
    }, e => console.error(e));
  }
  let visible = { l: 0, r: 1200 };
  function computeVisible() {
    if (!S) return;
    const r = S.svg.getBoundingClientRect(), c = $('scene').getBoundingClientRect();
    if (!r.width) return;
    visible = { l: Math.max(0, (c.left - r.left) / r.width * 1200), r: Math.min(1200, (c.right - r.left) / r.width * 1200) };
  }
  addEventListener('resize', computeVisible);

  /* =========================================================
     Engine voices (audio.js wraps the supplied AudioWorklet)
     ========================================================= */
  const AU = window.KMAudio;
  AU.volume = settings.volume; AU.muted = settings.muted;
  const voices = { p: null, o: null, gen: 0 };
  function startVoices() {
    if (view !== 'race' || !race) return;
    const gen = ++voices.gen, pc = race.player.spec.car, oc = race.opponent.spec.car;
    AU.ensure().then(ok => {
      if (!ok || gen !== voices.gen || view !== 'race') { audioNote(); return; }
      stopVoices(true);
      voices.p = AU.voice(pc.engineProfile, 0.5, false);
      voices.o = AU.voice(oc.engineProfile, 0.2, true); // the other lane: its own, quieter voice
      voices.state = [{}, {}];
      if (paused) AU.suspend(); else AU.resume();
      audioNote();
    });
  }
  function stopVoices(keepGen) { if (!keepGen) voices.gen++; for (const k of ['p', 'o']) if (voices[k]) { voices[k].stop(); voices[k] = null; } }
  function audioNote() { const n = $('audioNote'); if (n) { n.hidden = !AU.failed; n.textContent = AU.failed || ''; } }
  // Per-frame telemetry: RPM, throttle, boost (bar), road speed and tyre slip, plus discrete events.
  function feedVoices(P, O) {
    if (!voices.p) return;
    [[voices.p, race.player, P], [voices.o, race.opponent, O]].forEach(([v, l, pose], i) => {
      if (!v) return;
      const st = voices.state[i];
      const slip = l.launched ? Math.max(0, Math.min(1, (pose.vw - pose.v) / Math.max(pose.vw, 0.5))) : 0;
      v.set({ rpm: pose.rpm, throttle: l.throttle, boostBar: l.spec.turbo ? Math.max(0, pose.boost) : 0, speedKmh: pose.v * 3.6, slip });
      if (l.launched && !st.launched) v.event('launch');
      if (l.shifts !== (st.shifts || 0)) v.event('shift');
      st.launched = l.launched; st.shifts = l.shifts;
    });
    // start-tree beeps through the player's voice
    const tr = race.tree, vs = voices.state[0];
    if (tr) {
      const n = tr.amber.filter(a => race.t >= a).length;
      if (n > (vs.amber || 0)) voices.p.event('amber');
      if (race.t >= tr.green && !vs.green) voices.p.event('green');
      vs.amber = n; vs.green = race.t >= tr.green;
    } else { vs.amber = 0; vs.green = false; }
  }
  addEventListener('pagehide', () => { stopVoices(); AU.close(); });

  /* =========================================================
     Race state
     ========================================================= */
  let race = null, view = 'race', paused = false;
  const clock = { start: 0, pausedAt: 0, pausedTotal: 0 };
  let artP = null, artO = null, pressed = false, doneShownAt = null, alpha = 1, lastFrame = 0, bannerUntil = 0, evIndex = 0;
  let pitchP = 0, pitchO = 0;
  const tachFor = limit => makeDial($('rpm'), { max: Math.ceil(limit / 1000 + 0.6), step: 1, label: 'RPM × 1,000', color: ORANGE, redStart: Math.round(limit / 500) / 2 - 0.4 });
  const dials = { rpm: tachFor(7500), speed: makeDial($('speed'), { max: 320, step: 40, label: 'KM/H', color: MINT, redStart: 999 }) };
  $('leds').innerHTML = '<i></i>'.repeat(7);
  const leds = Array.from($('leds').children);
  const simNow = ts => (ts - clock.start - clock.pausedTotal) / 1000;

  function newRace() {
    const pc = byId[settings.player], oc = byId[settings.opponent];
    race = new KM.Race({ player: { car: pc, build: installed(pc) }, opponent: { car: oc, build: installed(oc) }, difficulty: settings.difficulty, autoShift: settings.autoShift, seed: (Math.random() * 2 ** 32) >>> 0 });
    clock.start = performance.now(); clock.pausedTotal = 0; paused = false; pressed = false; doneShownAt = null; evIndex = 0; bannerUntil = 0; greenShown = false; hideBanner();
    if (!S) buildScene();
    mountCars();
    if (dials.limit !== race.player.spec.limit) { dials.rpm = tachFor(race.player.spec.limit); dials.limit = race.player.spec.limit; }
    startVoices();
    $('order').innerHTML = [0, 1].map(() => '<div class="order"><b></b><strong></strong><span></span><span></span></div>').join('');
    orderRows = Array.from($('order').children).map(r => ({ pos: r.children[0], name: r.children[1], spd: r.children[2], gap: r.children[3], key: '' }));
    smokeParts.length = 0;
    setMatchupEnabled(true);
    if ($('slipDialog').open) $('slipDialog').close();
    announce(`${carName(pc)} versus ${carName(oc)}. Hold to stage.`);
    updateActionButton(true);
  }
  let orderRows = [];

  /* ---------- input ---------- */
  function press(ts) {
    if (!voices.p) startVoices();
    if (view !== 'race' || !race) return;
    if (paused) { resume(); return; }
    if (race.phase === 'done') { if (!$('slipDialog').open) newRace(); return; }
    if (pressed) return;
    pressed = true;
    race.input('down', Math.max(race.t, simNow(ts)));
    $('action').classList.add('held');
  }
  function release(ts) {
    if (!pressed) return;
    pressed = false; $('action').classList.remove('held');
    if (!race || paused) return;
    race.input('up', Math.max(race.t, simNow(ts)));
  }
  const isTyping = el => el && (el.tagName === 'INPUT' || el.tagName === 'SELECT' || el.tagName === 'TEXTAREA');
  const actionKey = e => e.code === 'Space' || e.code === 'ArrowUp' || e.code === 'KeyW';
  function spaceOwnedByPage(e) {
    const t = e.target;
    if (isTyping(t)) return false;
    if (e.code === 'Space' && t && t.tagName === 'BUTTON' && t.id !== 'action') return false; // let other buttons work with Space
    return true;
  }
  addEventListener('keydown', e => {
    if (view !== 'race' || $('slipDialog').open) return;
    if (actionKey(e) && spaceOwnedByPage(e)) { e.preventDefault(); if (!e.repeat) press(e.timeStamp); return; }
    if (e.code === 'Enter' && e.target.id === 'action') { e.preventDefault(); if (!e.repeat) press(e.timeStamp); return; }
    if (isTyping(e.target) || e.repeat) return;
    if (e.code === 'KeyP' || e.code === 'Escape') { e.preventDefault(); togglePause(); }
    else if (e.code === 'KeyR') { e.preventDefault(); newRace(); }
  });
  addEventListener('keyup', e => {
    if (view !== 'race') return;
    if ((actionKey(e) || (e.code === 'Enter' && e.target.id === 'action'))) { if (pressed) { e.preventDefault(); release(e.timeStamp); } }
  });
  const act = $('action');
  act.addEventListener('pointerdown', e => { if (e.button !== 0) return; e.preventDefault(); try { act.setPointerCapture(e.pointerId); } catch (_) { /* ok */ } press(e.timeStamp); });
  act.addEventListener('pointerup', e => release(e.timeStamp));
  act.addEventListener('pointercancel', e => release(e.timeStamp));
  act.addEventListener('lostpointercapture', e => release(e.timeStamp));
  act.addEventListener('contextmenu', e => e.preventDefault());

  /* ---------- pause ---------- */
  function pause(reason) {
    if (paused || !race) return;
    paused = true; clock.pausedAt = performance.now();
    if (pressed) { pressed = false; act.classList.remove('held'); }
    race.inputs.length = 0;
    race.applyInput({ type: 'cancel', t: race.t }); // a held throttle on the line is cancelled, never treated as a launch
    AU.suspend();
    showBanner(reason || 'Paused — press P or tap Resume', 'pause', Infinity);
    updateActionButton(true);
  }
  function resume() {
    if (!paused) return;
    clock.pausedTotal += performance.now() - clock.pausedAt; paused = false; AU.resume();
    hideBanner(); updateActionButton(true);
  }
  const togglePause = () => paused ? resume() : pause();
  document.addEventListener('visibilitychange', () => { if (document.hidden && view === 'race' && race && race.phase !== 'done') pause('Paused while the tab was hidden'); });
  addEventListener('blur', () => { if (pressed) release(performance.now()); });
  $('pauseBtn').onclick = () => togglePause();
  $('restartBtn').onclick = () => newRace();
  $('skipBtn').onclick = () => { if (race && race.player.finished) { race.fastForward(); clock.start = performance.now() - race.t * 1000 - clock.pausedTotal; } };

  /* ---------- banner + live region ---------- */
  function showBanner(text, cls, ms) {
    const b = $('banner'); b.textContent = text; b.className = 'banner ' + (cls || ''); b.hidden = false;
    bannerUntil = ms === Infinity ? Infinity : performance.now() + (ms || 1800);
  }
  function hideBanner() { $('banner').hidden = true; bannerUntil = 0; }
  function announce(text) { $('live').textContent = ''; setTimeout(() => { $('live').textContent = text; }, 30); }

  /* =========================================================
     Frame loop: fixed-step sim, interpolated drawing
     ========================================================= */
  function frame(now) {
    requestAnimationFrame(frame);
    const fdt = Math.min(0.1, (now - (lastFrame || now)) / 1000); lastFrame = now;
    if (view !== 'race' || !race) return;
    if (!paused) {
      let target = simNow(now);
      if (target - race.t > 0.5) { clock.start += (target - race.t - 0.05) * 1000; target = simNow(now); } // hitch guard
      alpha = race.advanceTo(target);
    }
    handleEvents();
    draw(fdt);
    if (bannerUntil !== Infinity && bannerUntil && now > bannerUntil) hideBanner();
    if (race.phase === 'done' && !paused) {
      if (doneShownAt == null) doneShownAt = now;
      else if (now - doneShownAt > 900 && !$('slipDialog').open && doneShownAt > 0) { doneShownAt = -1; showSlips(); }
    }
  }

  function handleEvents() {
    while (evIndex < race.events.length) {
      const ev = race.events[evIndex++];
      if (ev.type === 'stage') { setMatchupEnabled(false); announce('Staged. Build revs and release on green.'); }
      if (ev.type === 'unstage') { setMatchupEnabled(true); showBanner('Released before the tree — restage', '', 1600); announce('Released before the tree. Hold to stage again.'); }
      if (ev.type === 'red' && ev.lane === 0) { showBanner('Red light — you left early', 'red', 2500); announce('Red light. You left before green.'); }
      if (ev.type === 'red' && ev.lane === 1) { showBanner('Opponent red light', 'go', 2000); }
      if (ev.type === 'done') announce('Both cars finished.');
    }
    if (race.tree && !greenShown && race.t >= race.tree.green) {
      greenShown = true;
      if (!race.player.launched) { showBanner('Green — go!', 'go', 900); announce('Green!'); }
    }
    if (!race.tree) greenShown = false;
  }
  let greenShown = false;

  /* ---------- drawing ---------- */
  const lerp = (a, b, t) => a + (b - a) * t;
  const smokeParts = [];
  function lanePose(i) {
    const prev = race.prev[i], l = race.lanes[i].snapshot(), t = alpha;
    return { x: lerp(prev.x, l.x, t), v: lerp(prev.v, l.v, t), vw: lerp(prev.vw, l.vw, t), rpm: lerp(prev.rpm, l.rpm, t), wheel: lerp(prev.wheelAngle, l.wheelAngle, t), a: l.a, boost: lerp(prev.boost, l.boost, t) };
  }
  function draw(fdt) {
    const P = lanePose(0), O = lanePose(1), p = race.player, o = race.opponent;
    // camera locked to the player's nose
    const camX = P.x + (600 - PLAYER_NOSE_X) / NEAR;
    const sx = (d, ppm) => 600 + (d - camX) * ppm;
    S.hills.setAttribute('transform', `translate(${(-(camX * 1.2) % 1200 + 1200) % 1200 - 1200} 0)`);
    S.skyline.setAttribute('transform', `translate(${(-(camX * 5) % 1200 + 1200) % 1200 - 1200} 0)`);
    const period = 30, first = Math.floor((camX - 600 / TOWER) / period) - 1;
    S.towers.forEach((tw, k) => tw.setAttribute('transform', `translate(${sx((first + k) * period + 12, TOWER).toFixed(1)} 0)`));
    S.stripes.setAttribute('stroke-dashoffset', (camX * MID % 151).toFixed(1));
    S.ticks.setAttribute('stroke-dashoffset', (camX * NEAR % 85).toFixed(1));
    S.barrier.setAttribute('x', (-(camX * BARRIER % 65) - 65).toFixed(1)); S.barrier.setAttribute('width', '1330');
    S.boardEls.forEach(g => g.setAttribute('transform', `translate(${sx(+g.dataset.d, BARRIER).toFixed(1)} 146)`));
    const L = S.lineEls;
    L.sN.setAttribute('x', sx(0, NEAR) - 3); L.sF.setAttribute('x', sx(0, FAR) - 2);
    L.fN.setAttribute('x', sx(1000, NEAR) - 8); L.fF.setAttribute('x', sx(1000, FAR) - 5);
    // finish gantry spans both lanes in perspective
    const gFar = sx(1000, FAR), gNear = sx(1000, NEAR), gMid = sx(1000, MID);
    S.gFarLeg.setAttribute('d', `M${gFar - 150} 178V52`); S.gNearLeg.setAttribute('d', `M${gNear + 150} 282V52`);
    S.gBeam.setAttribute('d', `M${gFar - 160} 32H${gNear + 160}V70H${gFar - 160}Z`);
    S.gText.setAttribute('x', (gFar + gNear) / 2); S.gText.setAttribute('y', 57);
    S.gantryBack.style.display = (gNear + 170 < -50 || gFar - 170 > 1250) ? 'none' : '';
    // christmas tree at the start line, between the lanes
    S.tree.setAttribute('transform', `translate(${sx(1.5, MID).toFixed(1)} 215)`);
    drawTree();
    // cars
    if (artP) placeCar(artP, P, p, sx(P.x, NEAR), NEAR_BASE, NEAR, fdt);
    if (artO) placeCar(artO, O, o, sx(O.x, FAR), FAR_BASE, FAR, fdt);
    const ox = sx(O.x, FAR), oLen = artO ? artO.out.lengthM * FAR : 200;
    drawSmoke(fdt, sx);
    // off-screen opponent indicator
    const gap = O.x - P.x, eL = $('edgeL'), eR = $('edgeR');
    const oNose = ox, oTail = ox - oLen;
    if (oTail > visible.r - 10) { eR.hidden = false; eR.textContent = `${byId[settings.opponent].model} +${gap.toFixed(1)} m ▶`; } else eR.hidden = true;
    if (oNose < visible.l + 10) { eL.hidden = false; eL.textContent = `◀ ${byId[settings.opponent].model} −${Math.abs(gap).toFixed(1)} m`; } else eL.hidden = true;
    drawHUD(P, O);
    if (!paused) feedVoices(P, O);
  }
  function placeCar(art, pose, lane, noseX, baseY, ppm, fdt) {
    // body squat under acceleration (nose up), settles under braking
    const targetPitch = Math.max(-1.5, Math.min(2.4, (lane.a || 0) / 9.81 * 2.4));
    art.pitch += (targetPitch - art.pitch) * Math.min(1, fdt * 8);
    art.place(noseX, baseY, ppm, pose.wheel, art.pitch);
  }
  function drawTree() {
    const tr = race.tree, t = race.t;
    for (let i = 0; i < 2; i++) {
      const b = S.bulbs[i], l = race.lanes[i];
      const staged = !!tr;
      const on = (el, lit, color) => { el.setAttribute('fill', lit ? color : '#2a3033'); };
      on(b.pre, staged || race.phase === 'pre', '#f6f1d8'); on(b.stg, staged, '#f6f1d8');
      for (let k = 0; k < 3; k++) on(b['a' + k], staged && t >= tr.amber[k] && !(l.launched && t > tr.green + 1.5), '#ffb33b');
      on(b.gr, staged && t >= tr.green && !l.red, '#5df08f');
      on(b.rd, l.red, '#ff3b3b');
    }
  }
  function drawSmoke(fdt, sx) {
    for (let i = 0; i < 2; i++) {
      const l = race.lanes[i], art = i ? artO : artP;
      if (!paused && l.slipping && l.vw - l.v > 0.6 && Math.random() < 0.85) {
        if (!art) continue;
        smokeParts.push({ lane: i, d: l.x - art.wheelBack(l.spec.drive), age: 0, life: 0.9 + Math.random() * 0.6, drift: Math.random() * 0.8 });
      }
    }
    for (const sp of smokeParts) { sp.age += paused ? 0 : fdt; sp.d -= paused ? 0 : fdt * sp.drift; }
    while (smokeParts.length && smokeParts[0].age > smokeParts[0].life) smokeParts.shift();
    while (smokeParts.length > 50) smokeParts.shift();
    for (let i = 0; i < 2; i++) {
      const pool = S.smoke[i === 0 ? 0 : 1], parts = smokeParts.filter(s => s.lane === i).slice(-pool.length);
      pool.forEach((c, k) => {
        const sp = parts[k];
        if (!sp) { c.setAttribute('r', '0'); return; }
        const k1 = sp.age / sp.life, sc = i ? FAR : NEAR;
        c.setAttribute('cx', sx(sp.d, sc).toFixed(1)); c.setAttribute('cy', ((i ? FAR_BASE : NEAR_BASE) - 6 - k1 * 26 * (i ? 0.6 : 1)).toFixed(1));
        c.setAttribute('r', ((8 + k1 * 30) * (i ? 0.6 : 1)).toFixed(1)); c.setAttribute('opacity', (0.42 * (1 - k1)).toFixed(2));
      });
    }
  }

  /* ---------- HUD binding ---------- */
  let lastCue = '', lastAction = '';
  function drawHUD(P, O) {
    const p = race.player, o = race.opponent, pc = byId[settings.player], oc = byId[settings.opponent];
    const px = Math.min(1000, P.x), ox = Math.min(1000, O.x);
    $('dist').textContent = `${fmtInt(px)} / 1,000 m`;
    $('fill').style.width = (px / 10) + '%';
    $('oppTick').style.left = (ox / 10) + '%';
    // race order from actual lane distances (or crossing times once finished)
    const entries = [
      { name: pc.model, you: true, lane: p, x: P.x, v: P.v },
      { name: oc.model, you: false, lane: o, x: O.x, v: O.v }
    ];
    const cross = l => l.splits.m1000 != null ? l.reaction + l.splits.m1000 : Infinity;
    entries.sort((a, b) => {
      const ca = cross(a.lane), cb = cross(b.lane);
      if (isFinite(ca) || isFinite(cb)) return ca - cb;
      return b.x - a.x || (a.you ? -1 : 1);
    });
    entries.forEach((e, i) => {
      const row = orderRows[i];
      let gap;
      if (i === 0) gap = 'LEAD';
      else if (isFinite(cross(e.lane)) && isFinite(cross(entries[0].lane))) gap = '+' + (cross(e.lane) - cross(entries[0].lane)).toFixed(3) + ' s';
      else gap = '−' + Math.max(0, entries[0].x - e.x).toFixed(1) + ' m';
      if (e.lane.red) gap = 'RED';
      const key = i + e.name + e.you;
      if (row.key !== key) { row.key = key; row.pos.textContent = 'P' + (i + 1); row.name.innerHTML = ''; row.name.append(e.name); if (e.you) { const y = document.createElement('span'); y.className = 'you'; y.textContent = 'YOU'; row.name.append(y); } }
      row.spd.textContent = Math.round(e.v * 3.6) + ' km/h';
      row.gap.textContent = gap;
    });
    // cluster
    const rpm = Math.round(P.rpm), kmh = Math.round(P.v * 3.6);
    dials.rpm.set(rpm / 1000, fmtInt(rpm));
    dials.speed.set(P.v * 3.6, String(kmh));
    const sp = p.launched ? p.shiftPoint : null;
    if (sp) dials.rpm.band((sp - 600) / 1000, p.spec.limit / 1000, rpm >= sp - 600); else dials.rpm.band(null);
    dials.rpm.marker(!p.launched ? p.launchTarget / 1000 : null);
    const gearEl = $('gear');
    const gtxt = String(p.gear);
    if (gearEl.textContent !== gtxt) gearEl.textContent = gtxt;
    gearEl.classList.toggle('shifting', p.shiftT > 0);
    // shift lights: count of lit segments carries the timing as well as colour
    let lit = 0, flash = false;
    if (p.launched && !p.finished && sp) { lit = Math.max(0, Math.min(7, Math.ceil((rpm - (sp - 1400)) / 200))); flash = rpm >= sp; }
    else if (!p.launched && p.held) { lit = Math.max(0, Math.min(7, Math.round(rpm / p.launchTarget * 7))); }
    leds.forEach((el, k) => { el.classList.toggle('on', k < lit); el.classList.toggle('hot', k >= 4); });
    $('leds').classList.toggle('flash', flash);
    setCue(cueState(p, rpm, sp));
    // pods
    $('boost').textContent = p.spec.turbo ? P.boost.toFixed(2) : 'NA';
    $('egt').textContent = Math.round(p.egt);
    $('iat').textContent = Math.round(p.iat);
    $('afr').textContent = p.afr.toFixed(1);
    // timer
    let tt;
    if (p.launched) tt = `ET ${(p.finished ? p.splits.m1000 : p.runT).toFixed(p.finished ? 3 : 2)} s · RT ${p.reaction.toFixed(3)}`;
    else if (race.tree && race.t >= race.tree.green) tt = `Green +${(race.t - race.tree.green).toFixed(2)} s`;
    else tt = race.tree ? 'Tree running' : 'Not staged';
    $('time').textContent = tt;
    $('skipBtn').disabled = !(p.finished && race.phase !== 'done');
    updateActionButton();
  }
  function cueState(p, rpm, sp) {
    if (paused) return ['idle', 'square', 'Paused'];
    if (p.dns) return ['bad', 'cross', 'No start'];
    if (p.finished) return ['idle', 'square', 'Finished'];
    if (!p.launched) {
      if (race.phase === 'pre') return ['idle', 'circle', 'Hold to stage'];
      const green = race.t >= race.tree.green;
      if (!p.held) return green ? ['now', 'tri2', 'Go — hold & release'] : ['warn', 'circle', 'Hold to build revs'];
      const near = Math.abs(rpm - p.launchTarget) < 400;
      if (green) return ['now', 'tri2', 'Release — go!'];
      return near ? ['warn', 'diamond', 'On target · wait for green'] : ['warn', 'diamond', 'Building revs'];
    }
    if (p.red && race.t - p.launchT < 2) return ['bad', 'cross', 'Red light'];
    if (p.shiftT > 0) return ['idle', 'tri', 'Shifting'];
    if (p.spinning) return ['warn', 'wave', p.groundRpmNext() > 0.55 * p.spec.limit ? 'Wheelspin · shift' : 'Wheelspin · wait to hook'];
    if (p.cut) return ['bad', 'square', 'Limiter — shift!'];
    if (!sp) return ['', 'circle', 'Top gear · flat out'];
    if (rpm >= sp) return ['now', 'tri2', 'Shift now'];
    if (rpm >= sp - 700) return ['warn', 'tri', 'Get ready'];
    return ['', 'circle', 'On throttle'];
  }
  function setCue([cls, glyph, text]) {
    const key = cls + glyph + text;
    if (key === lastCue) return; lastCue = key;
    $('cue').className = 'shift ' + cls; $('cueGlyph').className = 'glyph ' + glyph; $('cueText').textContent = text;
  }
  function updateActionButton(force) {
    if (!race) return;
    const p = race.player;
    let label, hot = false;
    if (paused) label = 'Resume';
    else if (race.phase === 'done') label = 'Rematch';
    else if (race.phase === 'pre') label = 'Hold to stage & rev';
    else if (!p.launched && !p.dns) { label = pressed ? (race.t >= race.tree.green ? 'Release to launch!' : 'Release on green') : 'Hold to rev'; hot = race.t >= race.tree.green; }
    else if (p.finished || p.dns) label = 'Waiting for opponent…';
    else if (p.gear >= 6) label = 'Top gear';
    else { label = `Shift ▲ to ${p.gear + 1}`; hot = p.shiftPoint && p.rpm >= p.shiftPoint && !p.spinning; }
    const key = label + hot;
    if (key === lastAction && !force) return; lastAction = key;
    act.textContent = label; act.classList.toggle('hot', !!hot);
    $('pauseBtn').textContent = paused ? 'Resume' : 'Pause';
  }
  function setMatchupEnabled(on) { for (const el of $('matchup').elements) el.disabled = !on; }

  /* ---------- timing slips ---------- */
  function showSlips() {
    const r = race.results(), you = r.lanes[0], them = r.lanes[1];
    let title, sub = '';
    const margin = r.margin != null ? r.margin.toFixed(3) + ' s' : '';
    switch (r.outcome) {
      case 'double-foul': title = 'Double foul — no winner'; sub = 'Both cars left before green.'; break;
      case 'tie': title = 'Dead heat'; sub = 'Both cars crossed the 1,000 m beam together (within 0.0005 s).'; break;
      case 'foul': title = r.winner === 0 ? 'Opponent fouled — you win' : (you.dns ? 'No start — you lose' : 'Red light — you lose'); sub = r.winner === 0 ? `${them.car.model} left before green.` : (you.dns ? 'You did not launch.' : 'You left before green. A red light loses regardless of time.'); break;
      default: title = r.winner === 0 ? `You win by ${margin}` : `You lose by ${margin}`; sub = 'Winner is first across the line after green — reaction time counts.';
    }
    $('slipTitle').textContent = title; $('slipSub').textContent = sub;
    $('slips').innerHTML = '';
    r.lanes.forEach((ln, i) => {
      const art = document.createElement('article');
      const state = ln.red || ln.dns ? 'foul' : r.outcome === 'tie' ? 'tie' : r.winner === i ? 'win' : '';
      art.className = 'slip ' + state;
      const stamp = ln.red ? 'RED LIGHT' : ln.dns ? 'NO START' : r.outcome === 'tie' ? 'DEAD HEAT' : r.outcome === 'double-foul' ? '' : r.winner === i ? 'WIN' : '';
      const b = race.lanes[i].spec;
      art.innerHTML = `${stamp ? `<span class="stamp">${stamp}</span>` : ''}<small>${i ? 'Lane 2 · opponent · ' + KM.DIFFICULTY[race.difficulty].name : 'Lane 1 · you'}</small><h3></h3><dl>
        <dt>Reaction</dt><dd>${fmt(ln.reaction, 3)}</dd>
        <dt>60 ft (18.288 m)</dt><dd>${fmt(ln.splits.ft60, 3)}</dd>
        <dt>400 m</dt><dd>${fmt(ln.splits.m400, 3)}</dd>
        <dt>800 m</dt><dd>${fmt(ln.splits.m800, 3)}</dd>
        <dt>1,000 m ET</dt><dd>${fmt(ln.et, 3)}</dd>
        <dt>Finish speed</dt><dd>${ln.finishSpeed != null ? ln.finishSpeed.toFixed(1) + ' km/h' : '—'}</dd>
        <dt>Line to beam</dt><dd>${isFinite(ln.crossing) ? ln.crossing.toFixed(3) : '—'}</dd>
        <dt>Winning margin</dt><dd>${r.outcome === 'win' || r.outcome === 'foul' ? (r.winner === i ? (r.margin != null ? r.margin.toFixed(3) + ' s' : 'by foul') : '—') : r.outcome === 'tie' ? '0.000 s' : '—'}</dd>
        <dt>Build</dt><dd>${Math.round(b.hp)} hp · ${Math.round(b.mass)} kg${b.turbo ? ' · ' + b.boost.toFixed(2) + ' bar' : ''}</dd></dl>`;
      art.querySelector('h3').textContent = carName(ln.car);
      $('slips').appendChild(art);
    });
    $('slipDialog').showModal();
    $('rematchBtn').focus();
    updateActionButton(true);
    announce(title);
  }
  $('rematchBtn').onclick = () => { $('slipDialog').close(); newRace(); };
  $('retuneBtn').onclick = () => { $('slipDialog').close(); showView('garage'); gSelect(byId[settings.player]); };
  $('changeBtn').onclick = () => { $('slipDialog').close(); newRace(); $('pCar').focus(); };
  $('closeSlipBtn').onclick = () => { $('slipDialog').close(); act.focus(); };

  /* ---------- matchup selectors ---------- */
  function fillCarSelect(sel, value) {
    sel.innerHTML = '';
    const makes = [...new Set(CARS.map(c => c.make))];
    for (const mk of makes) {
      const og = document.createElement('optgroup'); og.label = mk + ' · ' + CARS.find(c => c.make === mk).origin;
      for (const c of CARS.filter(c => c.make === mk)) { const o = document.createElement('option'); o.value = c.id; o.textContent = c.model + (isTuned(c) ? ' • tuned' : ''); og.appendChild(o); }
      sel.appendChild(og);
    }
    sel.value = value;
  }
  function refreshSelectors() { fillCarSelect($('pCar'), settings.player); fillCarSelect($('oCar'), settings.opponent); $('diff').value = settings.difficulty; $('autoShift').checked = settings.autoShift; $('mute').checked = settings.muted; $('volume').value = Math.round(settings.volume * 100); }
  $('matchup').addEventListener('input', e => { if (e.target.id === 'volume') { settings.volume = +e.target.value / 100; AU.setVolume(settings.volume); } });
  $('matchup').addEventListener('change', e => {
    settings.player = $('pCar').value; settings.opponent = $('oCar').value; settings.difficulty = $('diff').value;
    settings.autoShift = $('autoShift').checked; settings.muted = $('mute').checked; settings.volume = +$('volume').value / 100; saveSettings();
    AU.setMuted(settings.muted); AU.setVolume(settings.volume);
    if (e.target.id === 'mute' || e.target.id === 'volume') { if (!voices.p) startVoices(); return; }
    if (race && (race.phase === 'pre' || race.phase === 'done')) newRace();
    if (e.target.tagName === 'SELECT') e.target.blur();
  });

  /* =========================================================
     Views
     ========================================================= */
  function showView(v) {
    if (v === view) return;
    if (v === 'garage' && race && race.phase !== 'pre' && race.phase !== 'done') pause();
    view = v;
    $('race-view').hidden = v !== 'race'; $('garage-view').hidden = v !== 'garage';
    document.querySelectorAll('.nav').forEach(b => { if (b.dataset.view === v) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current'); });
    if (v === 'race') {
      refreshSelectors();
      if (!race || race.phase === 'pre' || race.phase === 'done') newRace();
      requestAnimationFrame(computeVisible);
    } else { stopVoices(); gRender(); }
    scrollTo(0, 0);
  }
  document.querySelectorAll('.nav').forEach(b => b.onclick = () => showView(b.dataset.view));

  /* =========================================================
     Garage
     ========================================================= */
  let gCar = byId[settings.player], gDraft = null;
  const drafts = {}; // unsaved edits kept per car for this session
  const F = $('gForm');
  const val = n => F.elements[n];
  const radio = (n, v) => { for (const r of F.querySelectorAll(`input[name=${n}]`)) r.checked = r.value === String(v); };
  const radioVal = n => { const r = F.querySelector(`input[name=${n}]:checked`); return r ? r.value : null; };
  const gearRows = [];
  (function buildGearRows() {
    const tb = $('gGears').tBodies[0];
    for (let i = 0; i < 6; i++) {
      const tr = document.createElement('tr');
      tr.innerHTML = `<td>${['1st', '2nd', '3rd', '4th', '5th', '6th'][i]}</td><td><input type="number" min="0.5" max="5" step="0.01" aria-label="Gear ${i + 1} ratio"></td><td></td><td></td><td></td>`;
      tb.appendChild(tr); gearRows.push({ input: tr.querySelector('input'), inst: tr.children[2], prev: tr.children[3], shift: tr.children[4] });
    }
  })();

  function writeForm(b) {
    radio('intake', b.intake); radio('exhaust', b.exhaust); val('turbo').checked = b.turbo; val('boost').value = b.boost;
    const fb = KM.factoryBoost(gCar); val('turbo').disabled = fb > 0;
    $('turboLbl').textContent = fb > 0 ? `Factory turbo (stock ${fb.toFixed(2)} bar)` : 'Turbo kit (+18 kg)';
    radio('tyres', b.tyres); radio('weight', b.weight); radio('trans', b.trans);
    val('fd').value = b.fd; val('launch').value = b.launch;
    b.gears.forEach((g, i) => { gearRows[i].input.value = g.toFixed(2); });
    const L = b.look; val('factoryPaint').checked = !L.paint; val('paint').value = L.paint || SP.factoryPaint(gCar); val('rimColor').value = L.rimColor; val('rim').value = L.rim;
    val('wide').checked = L.kit === 'wide'; val('wing').checked = L.wing; val('low').checked = L.low; val('stripe').checked = L.stripe; val('stripeColor').value = L.stripeColor;
  }
  function readForm() {
    return {
      intake: +radioVal('intake'), exhaust: +radioVal('exhaust'), turbo: val('turbo').checked, boost: +val('boost').value,
      tyres: radioVal('tyres'), weight: +radioVal('weight'), trans: radioVal('trans'),
      fd: +val('fd').value, launch: +val('launch').value,
      gears: gearRows.map(r => parseFloat(r.input.value)),
      look: { paint: val('factoryPaint').checked ? null : val('paint').value, rimColor: val('rimColor').value, rim: val('rim').value, kit: val('wide').checked ? 'wide' : 'stock', wing: val('wing').checked, low: val('low').checked, stripe: val('stripe').checked, stripeColor: val('stripeColor').value }
    };
  }
  const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
  function describe(car, b) {
    const s = KM.stockBuild(car), out = [];
    if (b.intake) out.push(KM.OPTIONS.intake[b.intake].name + ' intake');
    if (b.exhaust) out.push(KM.OPTIONS.exhaust[b.exhaust].name + ' exhaust');
    if (b.turbo && (b.boost !== s.boost || !s.turbo)) out.push(`${s.turbo ? 'Boost' : 'Turbo kit'} ${b.boost.toFixed(2)} bar`);
    if (b.tyres !== 'street') out.push(KM.OPTIONS.tyres[b.tyres].name + ' tyres');
    if (b.weight) out.push('Weight ' + KM.OPTIONS.weight[b.weight].name.toLowerCase());
    if (b.trans !== 'street') out.push(KM.OPTIONS.trans[b.trans].name + ' transmission');
    if (b.fd !== s.fd) out.push(`Final drive ${b.fd.toFixed(2)}`);
    if (!same(b.gears, s.gears)) out.push('Custom ratios');
    if (b.launch !== s.launch) out.push(`Launch ${fmtInt(b.launch)} rpm`);
    if (!same(b.look, s.look)) out.push('Custom look');
    return out;
  }
  function diffList(a, b) {
    const out = [];
    const names = { intake: 'intake', exhaust: 'exhaust', turbo: 'turbo', boost: 'boost', tyres: 'tyres', weight: 'weight', trans: 'transmission', fd: 'final drive', launch: 'launch rpm', gears: 'gear ratios', look: 'appearance' };
    for (const k of Object.keys(names)) if (!same(a[k], b[k])) out.push(names[k]);
    return out;
  }

  const soloCache = new Map();
  function solo(car, b) {
    const key = car.id + JSON.stringify(b);
    if (!soloCache.has(key)) { if (soloCache.size > 200) soloCache.clear(); soloCache.set(key, KM.soloRun(car, b)); }
    return soloCache.get(key);
  }

  function gSelect(car) {
    if (gCar && gDraft) drafts[gCar.id] = gDraft;
    gCar = car;
    gDraft = drafts[car.id] ? clone(drafts[car.id]) : clone(installed(car));
    writeForm(gDraft);
    gRender();
    gList();
  }
  function gRender() {
    const car = gCar, inst = installed(car), stock = KM.stockBuild(car);
    $('gMake').textContent = `${car.origin} / ${car.make} · ${car.drive} · ${({ h: 'hatchback', s: 'sedan', c: 'coupe', f: 'fastback', m: 'mid-engine', r: 'roadster', v: 'tall utility', w: 'wagon', u: 'pickup' })[car.body]}`;
    $('gName').textContent = car.model;
    const fam = { triple: 'inline-3', four: 'inline-4', boxer: 'flat-4', five: 'inline-5', six: 'inline-6', v6: 'V6', rotary: 'twin-rotor rotary' }[car.voice.family] || car.voice.family;
    $('gVoice').textContent = `Voice: ${car.voice.litres.toFixed(1)} L ${fam}${car.voice.boostBar ? ' turbo' : ''} · redline ${fmtInt(car.voice.redline)} rpm`;
    $('gStatus').textContent = isTuned(car) ? 'Saved build' : 'Stock';
    $('gStatus').className = 'badge' + (isTuned(car) ? ' tuned' : '');
    const gearErr = KM.validateGears(gDraft.gears);
    gPreview(car, gDraft);
    const inst1 = describe(car, inst);
    $('gInstalled').textContent = 'Installed: ' + (inst1.length ? inst1.join(' · ') : 'stock — no modifications');
    const pend = diffList(inst, KM.normalizeBuild(car, gDraft));
    const dirty = !same(KM.normalizeBuild(car, gDraft), inst) || pend.length > 0;
    $('gPending').textContent = dirty ? 'Unsaved preview changes: ' + pend.join(', ') + ' — save to race with them.' : '';
    $('gPending').hidden = !dirty;
    // stats
    const rows = [];
    const valid = !gearErr;
    const draftB = valid ? KM.normalizeBuild(car, gDraft) : null;
    const runs = [solo(car, stock), solo(car, inst), draftB ? solo(car, draftB) : null];
    const specs = runs.map(r => r && r.spec);
    const cell = (v, ref, d, better) => {
      if (v == null) return '<td>—</td>';
      const cls = ref == null || Math.abs(v - ref) < 1e-9 ? '' : ((v > ref) === better ? 'up' : 'down');
      return `<td class="${cls}">${typeof d === 'function' ? d(v) : v.toFixed(d)}</td>`;
    };
    const line = (label, f, d, better) => rows.push(`<tr><th scope="row">${label}</th>${cell(f(0), null, d, better)}${cell(f(1), f(0), d, better)}${cell(f(2), f(1), d, better)}</tr>`);
    const S_ = i => specs[i], R_ = i => runs[i];
    line('Est. power (hp)', i => S_(i) && S_(i).hp, 0, true);
    line('Peak torque (N·m)', i => S_(i) && S_(i).tPeak, 0, true);
    line('Mass (kg)', i => S_(i) && S_(i).mass, 0, false);
    line('hp / tonne', i => S_(i) && S_(i).hp / S_(i).mass * 1000, 0, true);
    line('Sim 60 ft (s)', i => R_(i) && R_(i).splits.ft60, 3, false);
    line('Sim 400 m (s)', i => R_(i) && R_(i).splits.m400, 3, false);
    line('Sim 1,000 m (s)', i => R_(i) && R_(i).splits.m1000, 3, false);
    line('Finish speed (km/h)', i => R_(i) && R_(i).finishSpeed, 1, true);
    line('Wheelspin (s)', i => R_(i) && R_(i).spin, 2, false);
    $('gStats').tBodies[0].innerHTML = rows.join('');
    // gear table
    const instSpec = specs[1], prevSpec = valid ? specs[2] : null;
    gearRows.forEach((r, i) => {
      r.inst.textContent = Math.round(instSpec.gearSpeeds[i]) + ' km/h';
      r.prev.textContent = prevSpec ? Math.round(prevSpec.gearSpeeds[i]) + ' km/h' : '—';
      r.prev.className = prevSpec && Math.round(prevSpec.gearSpeeds[i]) !== Math.round(instSpec.gearSpeeds[i]) ? (prevSpec.gearSpeeds[i] > instSpec.gearSpeeds[i] ? 'up' : 'down') : '';
      r.shift.textContent = i < 5 && prevSpec ? `${fmtInt(prevSpec.shiftPoints[i])} · ${Math.round(prevSpec.shiftSpeeds[i])} km/h` : '—';
      const bad = gearErr && (!(r.input.valueAsNumber >= 0.5 && r.input.valueAsNumber <= 5) || (i > 0 && gDraft.gears[i] >= gDraft.gears[i - 1]));
      r.input.setAttribute('aria-invalid', bad ? 'true' : 'false');
    });
    $('gearErr').hidden = !gearErr; $('gearErr').textContent = gearErr ? gearErr + ' Fix this to save.' : '';
    $('boostOut').textContent = (+val('boost').value).toFixed(2) + ' bar';
    $('gGearsCap').textContent = `Gear ratios & predicted speed at the ${fmtInt(specs[1].limit)} rpm limiter`;
    val('paint').disabled = val('factoryPaint').checked; val('stripeColor').disabled = !val('stripe').checked;
    val('boost').disabled = !val('turbo').checked;
    $('fdOut').textContent = (+val('fd').value).toFixed(2);
    $('launchOut').textContent = fmtInt(+val('launch').value) + ' rpm';
    $('gSave').disabled = !dirty || !!gearErr;
    $('gDiscard').disabled = !dirty;
    $('gStock').disabled = same(KM.normalizeBuild(car, gDraft), stock);
    const preset = KM.PRESETS[car.id];
    $('gPreset').hidden = !preset; if (preset) $('gPreset').textContent = 'Load quick build: ' + preset.label;
    $('gRace').textContent = settings.player === car.id ? 'Race this car ✓' : 'Race this car';
    $('gOpp').textContent = settings.opponent === car.id ? 'Opponent ✓' : 'Set as opponent';
  }
  F.addEventListener('input', () => { gDraft = readForm(); if (!KM.validateGears(gDraft.gears)) gDraft = KM.normalizeBuild(gCar, gDraft); gRender(); });
  F.addEventListener('change', () => { gDraft = readForm(); gRender(); });
  $('gSave').onclick = () => {
    if (KM.validateGears(gDraft.gears)) return;
    const b = KM.normalizeBuild(gCar, gDraft);
    if (same(b, KM.stockBuild(gCar))) delete builds[gCar.id]; else builds[gCar.id] = b;
    saveBuilds(); delete drafts[gCar.id]; gDraft = clone(installed(gCar)); writeForm(gDraft);
    gRender(); gListUpdateOne(gCar); announce('Build saved for ' + carName(gCar));
  };
  $('gDiscard').onclick = () => { delete drafts[gCar.id]; gDraft = clone(installed(gCar)); writeForm(gDraft); gRender(); };
  $('gStock').onclick = () => { gDraft = KM.stockBuild(gCar); writeForm(gDraft); gRender(); };
  $('gPreset').onclick = () => { const p = KM.presetBuild(gCar); if (p) { gDraft = p; writeForm(gDraft); gRender(); } };
  $('gRace').onclick = () => { settings.player = gCar.id; saveSettings(); if (race && race.phase !== 'pre' && race.phase !== 'done') race = null; showView('race'); };
  $('gOpp').onclick = () => { settings.opponent = gCar.id; saveSettings(); gRender(); };

  // the same composite the race uses, on a canvas
  let gPrevGen = 0;
  function gPreview(car, draft) {
    const gen = ++gPrevGen, cv = $('gCanvas');
    SP.compose(car, lookOf(car, KM.normalizeBuild(car, draft).look)).then(out => {
      if (gen !== gPrevGen) return;
      SP.drawPreview(cv, out, 0); cv.setAttribute('aria-label', carName(car) + ' preview');
      $('gArtNote').hidden = SP.canvasOK !== false;
    }, e => console.error(e));
  }
  // Rev the selected car's own engine voice: blip to the limiter and back, with its boost if turbocharged.
  let gRevVoice = null, gRevRaf = 0;
  $('gRev').onclick = () => {
    const car = gCar, b = KM.normalizeBuild(car, gDraft), spec = KM.computeSpec(car, b);
    AU.ensure().then(ok => {
      audioNote(); $('gAudioNote').textContent = ok ? '' : AU.failed; $('gAudioNote').hidden = ok;
      if (!ok) return;
      AU.resume();
      if (gRevVoice) gRevVoice.stop(); cancelAnimationFrame(gRevRaf);
      const v = gRevVoice = AU.voice(car.engineProfile, 0.5, false), t0 = performance.now();
      let rpm = 900, boost = 0, lastT = t0;
      const tick = now => {
        const t = (now - t0) / 1000, dt = Math.min(0.05, (now - lastT) / 1000); lastT = now;
        const thr = (t > 0.4 && t < 1.5) || (t > 2.1 && t < 2.6) ? 1 : 0;
        rpm += thr ? Math.min(spec.limit - 80 - rpm, (spec.limit / 1.0) * dt) : -Math.min(rpm - 900, 3800 * dt);
        boost += ((spec.turbo && thr ? spec.boost * KM.boostBlend(rpm) : 0) - boost) * Math.min(1, dt / 0.15);
        v.set({ rpm, throttle: thr, boostBar: boost, speedKmh: 0, slip: 0 });
        if (t < 4 && gRevVoice === v && view === 'garage') gRevRaf = requestAnimationFrame(tick); else { v.stop(); if (gRevVoice === v) gRevVoice = null; }
      };
      gRevRaf = requestAnimationFrame(tick);
    });
  };

  // collection list: the photographed garage cards
  const thumbs = new Map();
  function thumbHTML(c) { return `<img src="${c.image}" alt="" loading="lazy" decoding="async" width="160" height="120">`; }
  function gList() {
    const term = $('gSearch').value.trim().toLowerCase(), f = $('gFilter').value, list = $('gList');
    let n = 0;
    if (!thumbs.size) {
      for (const c of CARS) {
        const btn = document.createElement('button'); btn.type = 'button';
        btn.innerHTML = thumbHTML(c) + `<span><small>${c.make} · ${c.drive}</small><strong></strong><small class="meta">${c.hp} hp · ${c.kg} kg</small></span>`;
        btn.querySelector('strong').textContent = c.model;
        btn.onclick = () => { gSelect(c); document.querySelector('.g-detail').scrollIntoView({ block: 'start', behavior: 'smooth' }); };
        thumbs.set(c.id, btn); list.appendChild(btn);
      }
    }
    for (const c of CARS) {
      const btn = thumbs.get(c.id);
      const hay = (c.make + ' ' + c.model + ' ' + c.origin + ' ' + c.drive).toLowerCase();
      const show = hay.includes(term) && (!f || (f === 'tuned' ? isTuned(c) : c.origin === f || c.drive === f));
      btn.hidden = !show; if (show) n++;
      btn.setAttribute('aria-pressed', String(c === gCar));
      const strong = btn.querySelector('strong');
      const want = c.model + (isTuned(c) ? ' •' : '');
      if (strong.textContent !== want) strong.textContent = want;
    }
    $('gCount').textContent = n + ' cars';
  }
  function gListUpdateOne(c) {
    const btn = thumbs.get(c.id); if (!btn) return;
    gList();
  }
  $('gSearch').oninput = gList; $('gFilter').onchange = gList;

  /* =========================================================
     Boot
     ========================================================= */
  refreshSelectors();
  buildScene();
  newRace();
  gSelect(gCar);
  requestAnimationFrame(frame);
  // test hooks (used by tests/e2e.js)
  window.__km = { get race() { return race; }, settings, builds, newRace, showView,
    get voices() { return voices; }, get art() { return { p: artP, o: artO }; },
    finishNow() { race.fastForward(); clock.start = performance.now() - race.t * 1000 - clock.pausedTotal; } };
})();
