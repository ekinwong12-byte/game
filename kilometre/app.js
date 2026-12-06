/* Kilometre — UI, scene, HUD and garage. Physics lives in sim.js (window.KM). */
(function () {
  'use strict';
  const KM = window.KM, CARS = window.KM_CARS;
  const byId = Object.fromEntries(CARS.map(c => [c.id, c]));
  const $ = id => document.getElementById(id);
  const SVGNS = 'http://www.w3.org/2000/svg';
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
     Car artwork: layered sprites (sprite.js) keyed from the green-screen renders in assets/green/
     ========================================================= */
  const SP = window.KMSprite;
  const lookOf = (car, look) => Object.assign({}, look, { paint: look.paint || null });

  /* =========================================================
     Analog dials: white face, black markings, red redline and needle, digital readout
     ========================================================= */
  let dialSeq = 0;
  function analog(el, o) {
    const id = 'dg' + (++dialSeq), A0 = 135, SW = 270;
    const clamp = v => Math.min(o.max, Math.max(o.min, v));
    const ang = v => A0 + SW * (clamp(v) - o.min) / (o.max - o.min);
    const pt = (a, r) => { const t = a * Math.PI / 180; return [100 + Math.cos(t) * r, 100 + Math.sin(t) * r]; };
    const P = (a, r) => pt(a, r).map(n => n.toFixed(2)).join(' ');
    const arc = (a0, a1, r) => `M${P(a0, r)} A${r} ${r} 0 ${a1 - a0 > 180 ? 1 : 0} 1 ${P(a1, r)}`;
    let ticks = '', nums = '';
    const n = Math.round((o.max - o.min) / o.minor);
    for (let i = 0; i <= n; i++) {
      const v = o.min + i * o.minor, q = (v - o.min) / o.major, major = Math.abs(q - Math.round(q)) < 1e-6;
      const red = o.red != null && v >= o.red - 1e-9;
      ticks += `<path d="M${P(ang(v), major ? (o.mini ? 66 : 69) : 76)}L${P(ang(v), 83)}" stroke="${red ? '#d6161d' : '#14171b'}" stroke-width="${major ? (o.mini ? 5 : 3.2) : 1.4}"/>`;
      if (major && !o.mini) { const [x, y] = pt(ang(v), o.small ? 52 : 56); nums += `<text x="${x.toFixed(1)}" y="${(y + 7).toFixed(1)}" fill="${red ? '#c8141b' : '#111'}">${o.fmt ? o.fmt(v) : v}</text>`; }
    }
    const redArc = o.red != null && o.red < o.max ? `<path d="${arc(ang(o.red), ang(o.max), 80)}" stroke="#d6161d" stroke-width="${o.mini ? 9 : 7}" fill="none"/>` : '';
    const ro = o.readout ? `<rect x="${o.small ? 52 : 50}" y="134" width="${o.small ? 96 : 100}" height="34" rx="5" fill="#0b1326" stroke="#2c3b5a"/><text class="ro" x="100" y="160" text-anchor="middle" font-size="${o.small ? 22 : 25}" font-weight="800" fill="#fff" font-family="Barlow,'Arial Narrow',Arial,sans-serif">0</text>` : '';
    const label = o.label ? `<text x="100" y="${o.small ? 82 : 78}" text-anchor="middle" font-size="${o.small ? 17 : 19}" font-weight="900" fill="#111" font-family="Barlow,'Arial Narrow',Arial,sans-serif" letter-spacing="1">${o.label}</text><text x="100" y="${o.small ? 97 : 94}" text-anchor="middle" font-size="11" font-weight="700" fill="#454a52" font-family="Barlow,Arial,sans-serif">${o.sub || ''}</text>` : '';
    el.innerHTML = `<svg viewBox="0 0 200 200" role="img" aria-label="${o.aria || o.label}"><defs><radialGradient id="${id}" cx=".42" cy=".32" r=".8"><stop offset="0" stop-color="#ffffff"/><stop offset=".72" stop-color="#eef0f3"/><stop offset="1" stop-color="#c3c8d0"/></radialGradient><linearGradient id="${id}b" x2="0" y2="1"><stop stop-color="#5d6d8c"/><stop offset=".5" stop-color="#1b2740"/><stop offset="1" stop-color="#46546f"/></linearGradient></defs>
<circle cx="100" cy="100" r="98" fill="url(#${id}b)"/><circle cx="100" cy="100" r="91" fill="#070d1a"/><circle class="face" cx="100" cy="100" r="88" fill="url(#${id})"/>
${redArc}<g>${ticks}</g><g text-anchor="middle" font-size="${o.small ? 17 : 19}" font-weight="800" font-family="Barlow,'Arial Narrow',Arial,sans-serif">${nums}</g>${label}${ro}
<g class="needle" transform="translate(100 100) rotate(${A0})"><path d="M${o.mini ? 84 : 86} 100L100 ${o.mini ? 94.5 : 96.4}L${o.mini ? 0 : 18} 100L100 ${o.mini ? 105.5 : 103.6}Z" fill="#e0141c" transform="translate(${o.mini ? 100 : 100} 0) translate(-100 0)"/></g>
<circle cx="100" cy="100" r="${o.mini ? 13 : 10}" fill="#141a24" stroke="#59657c" stroke-width="2"/></svg>`;
    // the needle path above points along +x from (100,100): rebuild it in a clean local frame
    const needle = el.querySelector('.needle');
    needle.innerHTML = `<path d="M-${o.mini ? 12 : 16} -${o.mini ? 5 : 3.6}L${o.mini ? 70 : 80} -1.1L${o.mini ? 70 : 80} 1.1L-${o.mini ? 12 : 16} ${o.mini ? 5 : 3.6}Z" fill="#e0141c"/>`;
    const roEl = el.querySelector('.ro'), svg = el.querySelector('svg');
    let lastA = null, lastT = null, lastHot = null;
    return {
      set(v, text, hot) {
        const a = ang(isFinite(v) ? v : o.min).toFixed(1);
        if (a !== lastA) { needle.setAttribute('transform', `translate(100 100) rotate(${a})`); lastA = a; }
        if (roEl && text != null && text !== lastT) { roEl.textContent = text; svg.setAttribute('aria-label', (o.aria || o.label) + ' ' + text); lastT = text; }
        if (!!hot !== lastHot) { svg.classList.toggle('hot', !!hot); lastHot = !!hot; }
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

  const sceneMarkup = `<svg id="sceneSvg" viewBox="0 0 1200 296" preserveAspectRatio="xMidYMax meet" role="img" aria-label="Side view of the drag strip"><defs>
<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#0f1628"/><stop offset=".45" stop-color="#253751"/><stop offset=".8" stop-color="#423d5c"/><stop offset="1" stop-color="#ba7772"/></linearGradient>
<linearGradient id="cone" x2="0" y2="1"><stop stop-color="#fff3cf" stop-opacity=".28"/><stop offset="1" stop-color="#fff3cf" stop-opacity="0"/></linearGradient>
<linearGradient id="track" x2="0" y2="1"><stop stop-color="#4a5254"/><stop offset=".5" stop-color="#394144"/><stop offset="1" stop-color="#30383a"/></linearGradient>
<pattern id="barrier" width="65" height="15" patternUnits="userSpaceOnUse"><rect width="65" height="15" fill="#c0c1ad"/><path d="M2 0v15" stroke="#666f69"/></pattern>
<pattern id="checker" width="8" height="8" patternUnits="userSpaceOnUse"><rect width="8" height="8" fill="#f2f2ea"/><rect width="4" height="4" fill="#15191b"/><rect x="4" y="4" width="4" height="4" fill="#15191b"/></pattern>
</defs>
<rect x="-1400" width="4000" height="162" fill="url(#sky)"/><g>${stars}</g><circle cx="925" cy="52" r="16" fill="#f5e6c8" opacity=".9"/>
<g id="hills"><path d="${hills}" fill="#3b3c50"/><path d="${hills}" fill="#3b3c50" transform="translate(1200 0)"/></g>
<g id="skyline"><g>${skyline}</g><g transform="translate(1200 0)">${skyline}</g></g>
<g id="towers">${tower.repeat(5)}</g>
<rect x="-1400" y="146" width="4000" height="150" fill="url(#track)"/>
<path d="M-1400 177h4000M-1400 279h4000" stroke="#737b79"/>
<path id="stripes" d="M-1500 215h4200" stroke="#c9c7ac" stroke-width="3" stroke-dasharray="68 83"/>
<path id="ticks" d="M-1500 284h4200" stroke="#5d6664" stroke-width="5" stroke-dasharray="20 65"/>
<rect id="barrierRect" y="145" width="1200" height="9" fill="url(#barrier)"/>
<g id="boards"></g>
<g id="lines"></g>
<g id="tree"><path d="M0 0V-118" stroke="#262d31" stroke-width="5"/><rect x="-21" y="-121" width="42" height="106" fill="#161c1f" stroke="#3a4448"/>${bulbs(-10, 1)}${bulbs(10, 0)}<path d="M-14 0h28" stroke="#262d31" stroke-width="4"/></g>
<g id="gantryBack"><path id="gFarLeg" stroke="#333f42" stroke-width="7"/><path id="gBeam" fill="#172020" stroke="#929888"/><text id="gText" text-anchor="middle" fill="#ffd3a7" font-family="monospace" letter-spacing="4" font-weight="bold" font-size="16">1,000 M  /  FINISH</text></g>
<g id="smokeFar"></g><g id="oppCar"></g>
<g id="smokeNear"></g><g id="playerCar"></g>
<g id="gantryFront"><path id="gNearLeg" stroke="#333f42" stroke-width="9"/></g>
<g id="beamG"><path id="beam" stroke="#ffc21a" stroke-width="4" stroke-dasharray="10 5" fill="none"/><text id="beamLabel" y="291" fill="#ffc21a" font-family="Barlow,Arial,sans-serif" font-weight="900" font-size="15" letter-spacing="1">FINISH 1,000 M</text></g>
</svg>`;

  let S = null; // scene element cache
  function buildScene() {
    $('sceneMount').innerHTML = sceneMarkup;
    const q = id => document.getElementById(id);
    S = { svg: q('sceneSvg'), hills: q('hills'), skyline: q('skyline'), towers: Array.from(q('towers').children), stripes: q('stripes'), ticks: q('ticks'), barrier: q('barrierRect'),
      boards: q('boards'), lines: q('lines'), tree: q('tree'), gFarLeg: q('gFarLeg'), gNearLeg: q('gNearLeg'), gBeam: q('gBeam'), gText: q('gText'),
      beam: q('beam'), beamLabel: q('beamLabel'), oppCar: q('oppCar'), gantryBack: q('gantryBack'), playerCar: q('playerCar'), smokeNear: q('smokeNear'), smokeFar: q('smokeFar') };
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
    const r = S.svg.getBoundingClientRect();
    if (!r.width) return;
    // Fit the view to the strip: always keep the band from the car roofs (y≈118) to the near kerb,
    // widen the view on wide/short screens rather than cropping the cars, crop the sides on tall ones.
    const asp = r.width / r.height, MIN_H = 178;
    let vh = Math.min(296, Math.max(MIN_H, 1200 / asp)), vw = vh * asp;
    if (vw < 1200 && vh >= 296) vw = Math.max(vw, 296 * asp);
    const vx = 600 - vw / 2, vy = 296 - vh;
    const vb = `${vx.toFixed(1)} ${vy.toFixed(1)} ${vw.toFixed(1)} ${vh.toFixed(1)}`;
    if (S.svg.getAttribute('viewBox') !== vb) S.svg.setAttribute('viewBox', vb);
    visible = { l: vx, r: vx + vw };
  }
  addEventListener('resize', computeVisible);
  if (window.ResizeObserver) new ResizeObserver(() => computeVisible()).observe($('scene'));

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
  let race = null, view = 'race', paused = false, screen = 'launch';
  const clock = { start: 0, pausedAt: 0, pausedTotal: 0 };
  let artP = null, artO = null, pressed = false, doneShownAt = null, alpha = 1, lastFrame = 0, bannerUntil = 0, evIndex = 0;
  const RV = $('race-view');
  const dials = {};
  const simNow = ts => (ts - clock.start - clock.pausedTotal) / 1000;
  let rec = []; // one snapshot pair per physics tick, for the photo-finish replay

  function buildDials(spec) {
    const lim = spec.limit / 1000, rmax = Math.ceil(lim + 0.3);
    dials.rpm = analog($('rpm'), { min: 0, max: rmax, major: 1, minor: rmax > 8 ? 0.5 : 0.25, red: Math.floor(lim * 2) / 2, label: 'RPM', sub: '×1000', readout: true, aria: 'Engine speed' });
    const top = Math.min(360, Math.max(180, Math.ceil(spec.gearSpeeds[5] * 1.05 / 40) * 40));
    dials.speed = analog($('speed'), { min: 0, max: top, major: top > 240 ? 40 : 20, minor: top > 240 ? 10 : 5, label: 'KM/H', readout: true, aria: 'Road speed' });
    const bmax = spec.turbo ? Math.max(1, Math.ceil((spec.boost + 0.3) * 2) / 2) : 1;
    dials.boost = analog($('boostDial'), { min: -1, max: bmax, major: 0.5, minor: 0.25, red: spec.turbo ? Math.min(bmax, Math.ceil(spec.boost * 4) / 4 + 0.25) : null, label: 'BOOST', sub: 'bar', readout: true, small: true, fmt: v => (v === 0 ? '0' : v.toFixed(1).replace('.0', '')), aria: 'Boost pressure' });
    dials.egt = analog($('egtDial'), { min: 0, max: 1000, major: 250, minor: 125, red: 900, mini: true, aria: 'Exhaust gas temperature' });
    dials.afr = analog($('afrDial'), { min: 10, max: 18, major: 2, minor: 1, red: 16, mini: true, aria: 'Air fuel ratio' });
    dials.iat = analog($('iatDial'), { min: 0, max: 100, major: 25, minor: 12.5, red: 70, mini: true, aria: 'Intake air temperature' });
    RV.classList.toggle('na', !spec.turbo);
  }

  function newRace() {
    const pc = byId[settings.player], oc = byId[settings.opponent];
    race = new KM.Race({ player: { car: pc, build: installed(pc) }, opponent: { car: oc, build: installed(oc) }, difficulty: settings.difficulty, autoShift: settings.autoShift, seed: (Math.random() * 2 ** 32) >>> 0 });
    rec = [];
    const step = race.step.bind(race), r0 = race;
    race.step = function () { step(); if (r0.player.launched || r0.opponent.launched) rec.push([r0.t, r0.lanes[0].snapshot(), r0.lanes[1].snapshot()]); };
    clock.start = performance.now(); clock.pausedTotal = 0; paused = false; pressed = false; doneShownAt = null; evIndex = 0; bannerUntil = 0; hideBanner();
    if (!S) buildScene();
    mountCars();
    buildDials(race.player.spec);
    $('order').innerHTML = [0, 1].map(() => '<tr><td class="pos"><b></b></td><td class="car"><strong></strong><small></small></td><td class="build"></td><td class="num spd"></td><td class="num gap"></td></tr>').join('');
    orderRows = Array.from($('order').children).map(r => ({ tr: r, pos: r.querySelector('.pos b'), name: r.querySelector('strong'), who: r.querySelector('small'), build: r.querySelector('.build'), spd: r.querySelector('.spd'), gap: r.querySelector('.gap'), key: '' }));
    smokeParts.length = 0; replay = null;
    setScreen('launch');
    announce(`${carName(pc)} versus ${carName(oc)}. Hold to stage.`);
    updateActionButton(true);
    startVoices();
  }
  let orderRows = [];

  /* ---------- the four screens ---------- */
  const TITLES = { launch: 'Launch', live: 'Live race', photo: 'Photo finish', results: 'Results' };
  function setScreen(s) {
    if (screen === s && RV.dataset.screen === s) return;
    screen = s; RV.dataset.screen = s;
    const ae = document.activeElement; // don't leave focus on a control the new screen hides
    if (ae && ae !== document.body && !ae.getClientRects().length) ae.blur();
    $('screenTitle').textContent = TITLES[s];
    $('statusHead').textContent = s === 'launch' ? 'Grid' : 'Gap';
    $('photo').hidden = s !== 'photo'; $('results').hidden = s !== 'results';
    if (s === 'photo' || s === 'results') { if (voices.p) voices.p.fade(0.25, 0.3); if (voices.o) voices.o.fade(0.25, 0.3); }
    requestAnimationFrame(computeVisible);
  }

  /* ---------- build summary (standings + result cards) ---------- */
  function stageOf(car, b) {
    const s = KM.stockBuild(car); let n = 0;
    if (b.intake) n++; if (b.exhaust) n++; if (b.turbo && !s.turbo) n += 2; else if (b.turbo && b.boost > s.boost) n++;
    if (b.tyres !== 'street') n++; if (b.weight) n++; if (b.trans !== 'street') n++; if (b.fd !== s.fd || !same(b.gears, s.gears)) n++;
    return n === 0 ? 0 : n <= 2 ? 1 : n <= 4 ? 2 : 3;
  }
  const induction = (spec) => spec.turbo ? (spec.turboKit ? 'T-kit' : (/gt-r-r3[2-5]|supra-a80|gto|chaser|mark-ii|stagea|rx-7-spirit|legacy|starlet/.test(spec.car.id) ? 'TT' : 'T')) : 'NA';
  function buildShort(spec) { const st = stageOf(spec.car, spec.build); return `${st ? 'STG' + st : 'STOCK'} ${spec.car.voice.litres.toFixed(1)} ${induction(spec)} ${Math.round(spec.hp)} HP`; }
  function buildLong(spec) {
    const st = stageOf(spec.car, spec.build), b = spec.build;
    const bits = [st ? 'Stage ' + st : 'Stock', `${spec.car.voice.litres.toFixed(1)} ${spec.car.voice.family === 'rotary' ? 'rotary' : ''} ${induction(spec)}${spec.turbo ? ' ' + b.boost.toFixed(2) + ' bar' : ''}`.replace(/\s+/g, ' '), KM.OPTIONS.tyres[b.tyres].name.toLowerCase() + ' tyres'];
    return { line: bits.join(' · '), power: `${Math.round(spec.hp)} HP / ${Math.round(spec.tPeak)} N·m · ${Math.round(spec.mass)} kg` };
  }

  /* ---------- input ---------- */
  function press(ts) {
    if (!voices.p) startVoices();
    if (view !== 'race' || !race) return;
    if (paused) { resume(); return; }
    if (screen === 'photo') { replayToggle(); return; }
    if (screen === 'results') { newRace(); return; }
    if (race.phase === 'done') return;
    if (pressed) return;
    pressed = true;
    race.input('down', Math.max(race.t, simNow(ts)));
    act.classList.add('held');
  }
  function release(ts) {
    if (!pressed) return;
    pressed = false; act.classList.remove('held');
    if (!race || paused) return;
    race.input('up', Math.max(race.t, simNow(ts)));
  }
  const isTyping = el => el && (el.tagName === 'INPUT' || el.tagName === 'SELECT' || el.tagName === 'TEXTAREA');
  const actionKey = e => e.code === 'Space' || e.code === 'ArrowUp' || e.code === 'KeyW';
  function spaceOwnedByPage(e) {
    const t = e.target;
    if (isTyping(t)) return false;
    // let other visible buttons work with Space; a button left focused on a screen that has since been hidden
    // (e.g. Rematch after it started the race) must not swallow the launch key
    if (e.code === 'Space' && t && t.tagName === 'BUTTON' && t.id !== 'action' && t.getClientRects().length) return false;
    return true;
  }
  const dialogOpen = () => $('settingsDlg').open;
  addEventListener('keydown', e => {
    if (view !== 'race' || dialogOpen()) return;
    if (actionKey(e) && spaceOwnedByPage(e)) { e.preventDefault(); if (!e.repeat) press(e.timeStamp); return; }
    if (e.code === 'Enter' && e.target.id === 'action') { e.preventDefault(); if (!e.repeat) press(e.timeStamp); return; }
    if (isTyping(e.target) || e.repeat) return;
    if (e.code === 'KeyP' || e.code === 'Escape') { e.preventDefault(); if (screen === 'photo') showResults(); else togglePause(); }
    else if (e.code === 'KeyR') { e.preventDefault(); newRace(); }
    else if (screen === 'photo' && (e.code === 'ArrowLeft' || e.code === 'ArrowRight')) { e.preventDefault(); replaySeek(replay.t + (e.code === 'ArrowLeft' ? -1 : 1) / 120); replay.playing = false; }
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
    if (paused || !race || screen === 'photo' || screen === 'results') return;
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
    if (screen === 'photo' || screen === 'results') { drawReplay(fdt); return; }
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
      else if (now - doneShownAt > 900 && doneShownAt > 0) { doneShownAt = -1; showPhotoFinish(); }
    }
  }

  function handleEvents() {
    while (evIndex < race.events.length) {
      const ev = race.events[evIndex++];
      if (ev.type === 'stage') announce('Staged. Build revs and release on green.');
      if (ev.type === 'unstage') { showBanner('Released before the tree — restage', '', 1600); announce('Released before the tree. Hold to stage again.'); }
      if (ev.type === 'red' && ev.lane === 0) { showBanner('Red light — you left early', 'red', 2500); announce('Red light. You left before green.'); }
      if (ev.type === 'red' && ev.lane === 1) { showBanner('Opponent red light', 'go', 2000); }
      if (ev.type === 'done') announce('Both cars finished.');
    }
    if (race.player.launched && screen === 'launch') setScreen('live');
  }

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
    drawWorld(P, O, camX, fdt, true);
    // off-screen opponent indicator
    const sx = (d, ppm) => 600 + (d - camX) * ppm;
    const gap = O.x - P.x, eL = $('edgeL'), eR = $('edgeR');
    const ox = sx(O.x, FAR), oLen = artO ? artO.out.lengthM * FAR : 200;
    const oNose = ox, oTail = ox - oLen;
    if (oTail > visible.r - 10) { eR.hidden = false; eR.textContent = `${byId[settings.opponent].model} +${gap.toFixed(1)} m ▶`; } else eR.hidden = true;
    if (oNose < visible.l + 10) { eL.hidden = false; eL.textContent = `◀ ${byId[settings.opponent].model} −${Math.abs(gap).toFixed(1)} m`; } else eL.hidden = true;
    drawHUD(P, O);
    if (!paused) feedVoices(P, O);
  }
  // Everything in the strip that depends only on the camera and the two car poses (live race and replay).
  function drawWorld(P, O, camX, fdt, live) {
    const p = race.player, o = race.opponent;
    const sx = (d, ppm) => 600 + (d - camX) * ppm;
    S.hills.setAttribute('transform', `translate(${(-(camX * 1.2) % 1200 + 1200) % 1200 - 1200} 0)`);
    S.skyline.setAttribute('transform', `translate(${(-(camX * 5) % 1200 + 1200) % 1200 - 1200} 0)`);
    const period = 30, first = Math.floor((camX - 600 / TOWER) / period) - 1;
    S.towers.forEach((tw, k) => tw.setAttribute('transform', `translate(${sx((first + k) * period + 12, TOWER).toFixed(1)} 0)`));
    S.stripes.setAttribute('stroke-dashoffset', (camX * MID % 151).toFixed(1));
    S.ticks.setAttribute('stroke-dashoffset', (camX * NEAR % 85).toFixed(1));
    S.barrier.setAttribute('x', (-(camX * BARRIER % 65) - 1365).toFixed(1)); S.barrier.setAttribute('width', '4000');
    S.boardEls.forEach(g => g.setAttribute('transform', `translate(${sx(+g.dataset.d, BARRIER).toFixed(1)} 146)`));
    const L = S.lineEls;
    L.sN.setAttribute('x', sx(0, NEAR) - 3); L.sF.setAttribute('x', sx(0, FAR) - 2);
    L.fN.setAttribute('x', sx(1000, NEAR) - 8); L.fF.setAttribute('x', sx(1000, FAR) - 5);
    const gFar = sx(1000, FAR), gNear = sx(1000, NEAR);
    S.gFarLeg.setAttribute('d', `M${gFar - 150} 178V52`); S.gNearLeg.setAttribute('d', `M${gNear + 150} 282V52`);
    S.gBeam.setAttribute('d', `M${gFar - 160} 32H${gNear + 160}V70H${gFar - 160}Z`);
    S.gText.setAttribute('x', (gFar + gNear) / 2); S.gText.setAttribute('y', 57);
    S.gantryBack.style.display = (gNear + 170 < -50 || gFar - 170 > 1250) ? 'none' : '';
    // photo-finish beam: one line across both lanes at exactly 1,000 m
    S.beam.setAttribute('d', `M${gFar.toFixed(1)} 176L${gNear.toFixed(1)} 281`);
    S.beamLabel.setAttribute('x', (gNear + 10).toFixed(1));
    S.tree.setAttribute('transform', `translate(${sx(1.5, MID).toFixed(1)} 215)`);
    drawTree();
    if (artP) placeCar(artP, P, p, sx(P.x, NEAR), NEAR_BASE, NEAR, fdt);
    if (artO) placeCar(artO, O, o, sx(O.x, FAR), FAR_BASE, FAR, fdt);
    drawSmoke(live ? fdt : 0, sx);
  }
  function placeCar(art, pose, lane, noseX, baseY, ppm, fdt) {
    // body squat under acceleration (nose up), settles under braking
    const targetPitch = Math.max(-1.5, Math.min(2.4, (pose.a || 0) / 9.81 * 2.4));
    art.pitch += (targetPitch - art.pitch) * Math.min(1, (fdt || 0.016) * 8);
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
    for (let i = 0; i < 2 && fdt > 0; i++) {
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
  let lastCue = '', lastAction = '', lastCount = '', lastChip = '';
  const setText = (el, t) => { if (el.textContent !== t) el.textContent = t; };
  function gridStatus(l) {
    if (l.red) return ['RED LIGHT', 'bad'];
    if (l.dns) return ['NO START', 'bad'];
    if (race.phase === 'pre') return [l.held ? 'STAGING' : 'PRE-STAGE', ''];
    if (race.t >= race.tree.green) return ['GO', 'go'];
    return [l.ai || l.held ? 'STAGED' : 'ROLLED OUT', l.ai || l.held ? 'ok' : 'bad'];
  }
  function drawHUD(P, O) {
    const p = race.player, o = race.opponent, pc = byId[settings.player], oc = byId[settings.opponent];
    const px = Math.min(1000, P.x), ox = Math.min(1000, O.x);
    setText($('dist'), `${fmtInt(px)} / 1,000 m`);
    $('fill').style.width = (px / 10) + '%';
    $('oppTick').style.left = (ox / 10) + '%';
    // standings, in race order (crossing time once someone has finished)
    const entries = [
      { name: carName(pc), you: true, lane: p, x: P.x, v: P.v },
      { name: carName(oc), you: false, lane: o, x: O.x, v: O.v }
    ];
    const cross = l => l.splits.m1000 != null ? l.reaction + l.splits.m1000 : Infinity;
    entries.sort((a, b) => {
      if (a.lane.red !== b.lane.red) return a.lane.red ? 1 : -1;
      const ca = cross(a.lane), cb = cross(b.lane);
      if (isFinite(ca) || isFinite(cb)) return ca - cb;
      return b.x - a.x || (a.you ? -1 : 1);
    });
    entries.forEach((e, i) => {
      const row = orderRows[i];
      let gap, cls = '';
      if (screen === 'launch') [gap, cls] = gridStatus(e.lane);
      else if (e.lane.red) { gap = 'RED'; cls = 'bad'; }
      else if (i === 0) { gap = 'LEAD'; cls = 'lead'; }
      else if (isFinite(cross(e.lane)) && isFinite(cross(entries[0].lane))) gap = '+' + (cross(e.lane) - cross(entries[0].lane)).toFixed(3) + ' s';
      else gap = '+' + Math.max(0, entries[0].x - e.x).toFixed(1) + ' m';
      const key = i + e.name + e.you;
      if (row.key !== key) {
        row.key = key; row.pos.textContent = 'P' + (i + 1); row.tr.classList.toggle('you', e.you);
        row.name.textContent = e.name; row.who.textContent = e.you ? 'You' : 'CPU · ' + KM.DIFFICULTY[race.difficulty].name;
        row.build.textContent = buildShort(e.lane.spec);
      }
      setText(row.spd, String(Math.round(e.v * 3.6)));
      setText(row.gap, gap); row.gap.className = 'num gap ' + cls;
    });
    // cluster
    const rpm = Math.round(P.rpm), kmh = Math.round(P.v * 3.6), sp = p.launched ? p.shiftPoint : null;
    dials.rpm.set(rpm / 1000, fmtInt(rpm), p.launched && sp && rpm >= sp);
    dials.speed.set(P.v * 3.6, String(kmh));
    dials.boost.set(p.spec.turbo ? P.boost : 0, p.spec.turbo ? P.boost.toFixed(2) : 'NA');
    dials.egt.set(p.egt); dials.afr.set(p.afr); dials.iat.set(p.iat);
    setText($('egt'), String(Math.round(p.egt))); setText($('afr'), p.afr.toFixed(1)); setText($('iat'), String(Math.round(p.iat)));
    const gearEl = $('gear'), lc = !p.launched && (p.held || !!race.tree) && !p.red;
    setText(gearEl, lc ? 'LC' : String(p.gear));
    gearEl.classList.toggle('lc', lc);
    gearEl.classList.toggle('shifting', p.shiftT > 0);
    setText($('gearCap'), lc ? 'Launch ctrl' : p.launched ? 'Gear' : 'Gear · 1st');
    setCue(cueState(p, rpm, sp));
    drawCountdown(p);
    // launch-control chip (bottom of the track): launch RPM + the exact control to use
    let chip, chipCls = '';
    if (screen !== 'launch') chip = '';
    else if (p.red) { chip = 'Red light'; chipCls = 'bad'; }
    else if (race.phase === 'pre') chip = `Launch control · ${fmtInt(p.launchTarget)} rpm · Hold to stage`;
    else if (!p.held) { chip = race.t >= race.tree.green ? 'Green — hold, then release to launch' : `Hold to build ${fmtInt(p.launchTarget)} rpm`; chipCls = 'warn'; }
    else if (race.t >= race.tree.green) { chip = '▲ Release to launch!'; chipCls = 'go'; }
    else if (Math.abs(rpm - p.launchTarget) < 400) { chip = `Launch control : ready · ${fmtInt(p.launchTarget)} rpm · release on green`; chipCls = 'ready'; }
    else { chip = `Building revs · ${fmtInt(rpm)} / ${fmtInt(p.launchTarget)} rpm`; chipCls = 'warn'; }
    if (chip + chipCls !== lastChip) { lastChip = chip + chipCls; const c = $('lcChip'); c.hidden = !chip; c.textContent = chip; c.className = 'lc-chip ' + chipCls; }
    // timer
    let tt;
    if (p.launched) tt = `ET ${(p.finished ? p.splits.m1000 : p.runT).toFixed(p.finished ? 3 : 2)} s · RT ${p.reaction.toFixed(3)}`;
    else if (race.tree && race.t >= race.tree.green) tt = `Green +${(race.t - race.tree.green).toFixed(2)} s`;
    else tt = race.tree ? 'Tree running' : 'Not staged';
    setText($('time'), tt);
    $('skipBtn').disabled = !(p.finished && race.phase !== 'done');
    updateActionButton();
  }
  // Countdown over the track: the three ambers become 3 · 2 · 1, then GO (text and colour together).
  function drawCountdown(p) {
    const tr = race.tree; let txt = '', cls = '';
    if (p.red) { txt = 'RED'; cls = 'bad'; }
    else if (tr && race.t < tr.green) { const n = tr.amber.filter(a => race.t >= a).length; if (n) { txt = String(4 - n); cls = 'amber'; } }
    else if (tr && race.t < tr.green + 0.9) { txt = 'GO'; cls = 'go'; }
    if (txt + cls === lastCount) return; lastCount = txt + cls;
    const c = $('countdown'); c.hidden = !txt; c.textContent = txt; c.className = 'countdown ' + cls;
    if (txt) { c.style.animation = 'none'; void c.offsetWidth; c.style.animation = ''; }
  }
  function cueState(p, rpm, sp) {
    if (paused) return ['idle', 'square', 'Paused'];
    if (p.dns) return ['bad', 'cross', 'No start'];
    if (p.finished) return ['idle', 'square', 'Finished'];
    if (!p.launched) {
      if (race.phase === 'pre') return ['idle', 'circle', 'Hold to stage'];
      const green = race.t >= race.tree.green;
      if (!p.held) return green ? ['now', 'tri2', 'Hold & release'] : ['warn', 'circle', 'Hold to rev'];
      if (green) return ['now', 'tri2', 'Release!'];
      return Math.abs(rpm - p.launchTarget) < 400 ? ['warn', 'diamond', 'Ready · wait'] : ['warn', 'diamond', 'Building revs'];
    }
    if (p.red && race.t - p.launchT < 2) return ['bad', 'cross', 'Red light'];
    if (p.shiftT > 0) return ['idle', 'tri', 'Shifting'];
    if (p.spinning) return ['warn', 'wave', p.groundRpmNext() > 0.55 * p.spec.limit ? 'Spin · shift' : 'Spin · wait'];
    if (p.cut) return ['bad', 'square', 'Limiter — shift!'];
    if (!sp) return ['', 'circle', 'Top gear'];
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
    else if (race.phase === 'pre') label = 'Hold to stage';
    else if (!p.launched && !p.dns) { label = pressed ? (race.t >= race.tree.green ? 'Release to launch!' : 'Release on green') : 'Hold to rev'; hot = race.t >= race.tree.green; }
    else if (p.finished || p.dns) label = 'Waiting…';
    else if (p.gear >= 6) label = 'Top gear';
    else { label = `Shift ▲ ${p.gear + 1}`; hot = p.shiftPoint && p.rpm >= p.shiftPoint && !p.spinning; }
    const key = label + hot;
    if (key === lastAction && !force) return; lastAction = key;
    act.textContent = label; act.classList.toggle('hot', !!hot);
    $('pauseBtn').textContent = paused ? 'Resume' : 'Pause';
  }

  /* =========================================================
     Photo finish: replay of the recorded ticks, through the same scene
     ========================================================= */
  let replay = null;
  function crossings() {
    const tr = race.tree, out = [];
    race.lanes.forEach((l, i) => { if (l.splits.m1000 != null && l.launchT != null) out.push({ lane: i, t: l.launchT + l.splits.m1000, et: l.splits.m1000 }); });
    return out.sort((a, b) => a.t - b.t);
  }
  function showPhotoFinish() {
    const cs = crossings();
    if (!rec.length || !cs.length) { showResults(); return; }
    const t0 = rec[0][0], t1 = rec[rec.length - 1][0];
    replay = { from: Math.max(t0, cs[0].t - 2.2), to: Math.min(t1, cs[cs.length - 1].t + 1.2), t: 0, playing: true, rate: 0.5, cs, flash: -1 };
    replay.t = replay.from;
    // scrubber markers at each crossing
    const span = replay.to - replay.from;
    $('scrubMarks').innerHTML = cs.map(c => `<i style="left:${((c.t - replay.from) / span * 100).toFixed(2)}%" class="${c.lane ? 'opp' : 'you'}" title="${c.lane ? 'Opponent' : 'You'} crossing"></i>`).join('');
    $('scrub').max = String(Math.round(span * 1000)); $('scrub').value = '0';
    $('jumps').innerHTML = cs.map((c, k) => `<button type="button" data-t="${c.t}">P${k + 1} crossing</button>`).join('');
    $('jumps').querySelectorAll('button').forEach(b => b.onclick = () => { replay.playing = false; replaySeek(+b.dataset.t); });
    setRate(0.5);
    setScreen('photo');
    announce('Photo finish replay. Press Results to see the timing.');
    $('playBtn').focus();
  }
  function replayToggle() { if (!replay) return; if (replay.t >= replay.to - 1e-6) replay.t = replay.from; replay.playing = !replay.playing; }
  function replaySeek(t) { if (!replay) return; replay.t = Math.max(replay.from, Math.min(replay.to, t)); }
  function setRate(r) { if (replay) replay.rate = r; $('rateBtn').textContent = r === 0.5 ? '0.5×' : '1×'; $('rateBtn').setAttribute('aria-pressed', String(r === 0.5)); $('rateTag').textContent = r === 0.5 ? '0.5×' : '1×'; }
  function recPose(t) {
    let lo = 0, hi = rec.length - 1;
    while (hi - lo > 1) { const m = (lo + hi) >> 1; if (rec[m][0] <= t) lo = m; else hi = m; }
    const a = rec[lo], b = rec[hi], k = b[0] > a[0] ? Math.max(0, Math.min(1, (t - a[0]) / (b[0] - a[0]))) : 0;
    return [1, 2].map(i => ({ x: lerp(a[i].x, b[i].x, k), v: lerp(a[i].v, b[i].v, k), vw: lerp(a[i].vw, b[i].vw, k), rpm: lerp(a[i].rpm, b[i].rpm, k), wheel: lerp(a[i].wheelAngle, b[i].wheelAngle, k), a: a[i].a, boost: lerp(a[i].boost, b[i].boost, k) }));
  }
  const fmtClock = s => { s = Math.max(0, s); const m = Math.floor(s / 60); return `${m}:${(s - m * 60).toFixed(2).padStart(5, '0')}`; };
  function drawReplay(fdt) {
    if (!replay || screen !== 'photo') return;
    if (replay.playing) { replay.t += fdt * replay.rate; if (replay.t >= replay.to) { replay.t = replay.to; replay.playing = false; } }
    const [P, O] = recPose(replay.t);
    // camera follows the pair, then holds on the beam so both crossings happen in frame
    const lead = Math.max(P.x, O.x), camX = Math.min(1000 + 2.5, lead - 1.5);
    drawWorld(P, O, camX, fdt, false);
    $('edgeL').hidden = $('edgeR').hidden = true;
    // crossing frame: within one display frame of a car's interpolated crossing
    const tr = race.tree, near = replay.cs.findIndex(c => Math.abs(c.t - replay.t) <= Math.max(1 / 60, fdt * replay.rate));
    const hit = near >= 0 ? replay.cs[near] : null, passed = replay.cs.filter(c => replay.t >= c.t - 1e-6);
    $('scene').classList.toggle('crossing', !!hit);
    S.beam.classList.toggle('hit', !!hit);
    const lbl = $('crossLabel');
    if (passed.length) {
      const c = passed[passed.length - 1], who = carName(race.lanes[c.lane].spec.car);
      lbl.hidden = false; lbl.className = 'cross-label' + (hit ? ' hit' : '');
      setText(lbl, `P${passed.length} · ${who} · ET ${c.et.toFixed(3)} s` + (passed.length === 2 ? ` · margin ${(replay.cs[1].t - replay.cs[0].t).toFixed(3)} s` : ''));
    } else lbl.hidden = true;
    setText($('replayClock'), `${fmtClock(replay.t - tr.green)} / ${fmtClock(replay.to - tr.green)}`);
    const v = String(Math.round((replay.t - replay.from) * 1000)); if ($('scrub').value !== v && !scrubbing) $('scrub').value = v;
    $('playBtn').textContent = replay.playing ? '❚❚' : '▶'; $('playBtn').setAttribute('aria-label', replay.playing ? 'Pause replay' : 'Play replay');
  }
  let scrubbing = false;
  $('scrub').addEventListener('input', () => { scrubbing = true; if (replay) { replay.playing = false; replaySeek(replay.from + +$('scrub').value / 1000); } });
  $('scrub').addEventListener('change', () => { scrubbing = false; });
  $('playBtn').onclick = () => replayToggle();
  $('rateBtn').onclick = () => setRate(replay && replay.rate === 0.5 ? 1 : 0.5);
  $('toResults').onclick = () => showResults();

  /* =========================================================
     Results: one card per racer in finishing order
     ========================================================= */
  function showResults() {
    const r = race.results();
    const order = r.lanes.slice().sort((a, b) => {
      const fa = a.red || a.dns, fb = b.red || b.dns;
      if (fa !== fb) return fa ? 1 : -1;
      return a.crossing - b.crossing;
    });
    let title;
    switch (r.outcome) {
      case 'double-foul': title = 'Double foul — no winner'; break;
      case 'tie': title = 'Dead heat'; break;
      case 'foul': title = r.winner === 0 ? 'Opponent fouled — you win' : (r.lanes[0].dns ? 'No start — you lose' : 'Red light — you lose'); break;
      default: title = r.winner === 0 ? `You win by ${r.margin.toFixed(3)} s` : `You lose by ${r.margin.toFixed(3)} s`;
    }
    $('resultTitle').textContent = title;
    $('resultCards').innerHTML = '';
    order.forEach((ln, k) => {
      const i = ln.lane, spec = race.lanes[i].spec, bl = buildLong(spec), win = r.winner === i && r.outcome !== 'tie';
      const foul = ln.red ? 'Red light' : ln.dns ? 'No start' : '';
      const card = document.createElement('article');
      card.className = 'rcard' + (win ? ' win' : '') + (foul ? ' foul' : '') + (i === 0 ? ' you' : '');
      const margin = win && r.margin != null && r.outcome === 'win' ? `Wins by ${r.margin.toFixed(3)} s` : win && r.outcome === 'foul' ? 'Wins — opponent fouled' : r.outcome === 'tie' ? 'Dead heat' : (!foul && r.margin != null && r.outcome === 'win' ? `+${r.margin.toFixed(3)} s` : '');
      card.innerHTML = `<div class="rc-top"><b class="rc-pos">P${k + 1}</b><div class="rc-name"><h3></h3><small>${i === 0 ? 'You' : 'CPU · ' + KM.DIFFICULTY[race.difficulty].name} · lane ${i + 1}</small><p class="rc-build"></p><p class="rc-power"></p></div><canvas class="rc-car" aria-hidden="true"></canvas></div>
        <div class="rc-stats"><div><small>400 m</small><b>${fmt(ln.splits.m400, 2)}<i> s</i></b></div><div class="et"><small>1,000 m (ET)</small><b>${fmt(ln.et, 3)}<i> s</i></b></div><div><small>Trap speed</small><b>${ln.finishSpeed != null ? Math.round(ln.finishSpeed) : '—'}<i> km/h</i></b></div></div>
        <div class="rc-foot"><span>RT ${fmt(ln.reaction, 3)}</span><span>60 ft ${fmt(ln.splits.ft60, 3)}</span><span>800 m ${fmt(ln.splits.m800, 2)}</span>${foul ? `<span class="tag bad">✕ ${foul}</span>` : margin ? `<span class="tag ${win ? 'win' : ''}">${win ? '★ ' : ''}${margin}</span>` : ''}</div>`;
      card.querySelector('h3').textContent = carName(spec.car);
      card.querySelector('.rc-build').textContent = bl.line; card.querySelector('.rc-power').textContent = bl.power;
      $('resultCards').appendChild(card);
      SP.compose(spec.car, lookOf(spec.car, spec.build.look)).then(out => SP.drawPreview(card.querySelector('canvas'), out, 0), () => {});
    });
    setScreen('results');
    announce(title);
    $('rematchBtn').focus();
  }
  $('rematchBtn').onclick = () => newRace();
  $('garageBtn').onclick = () => { showView('garage'); gSelect(byId[settings.player]); };
  $('replayBtn').onclick = () => { if (replay) { setScreen('photo'); replay.t = replay.from; replay.playing = true; } else showPhotoFinish(); };
  $('changeBtn').onclick = () => openSettings();

  /* ---------- settings: matchup, difficulty, audio, landscape ---------- */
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
  function openSettings() { refreshSelectors(); const d = $('settingsDlg'); if (!d.open) d.showModal(); }
  $('settingsBtn').onclick = () => { if (race && race.phase !== 'pre' && race.phase !== 'done') pause(); openSettings(); };
  $('closeSettings').onclick = () => $('settingsDlg').close();
  $('settingsDlg').addEventListener('close', () => { act.focus({ preventScroll: true }); });
  $('matchup').addEventListener('input', e => { if (e.target.id === 'volume') { settings.volume = +e.target.value / 100; AU.setVolume(settings.volume); } });
  $('matchup').addEventListener('change', e => {
    const before = settings.player + settings.opponent + settings.difficulty + settings.autoShift;
    settings.player = $('pCar').value; settings.opponent = $('oCar').value; settings.difficulty = $('diff').value;
    settings.autoShift = $('autoShift').checked; settings.muted = $('mute').checked; settings.volume = +$('volume').value / 100; saveSettings();
    AU.setMuted(settings.muted); AU.setVolume(settings.volume);
    if (e.target.id === 'mute' || e.target.id === 'volume') { if (!voices.p) startVoices(); return; }
    if (before !== settings.player + settings.opponent + settings.difficulty + settings.autoShift && race && (race.phase === 'pre' || race.phase === 'done' || paused)) newRace();
  });
  // Landscape play: fullscreen + orientation lock where the browser allows it.
  async function goLandscape() {
    try { if (!document.fullscreenElement && document.documentElement.requestFullscreen) await document.documentElement.requestFullscreen({ navigationUI: 'hide' }); } catch (e) { /* not allowed */ }
    try { if (window.screen.orientation && window.screen.orientation.lock) await window.screen.orientation.lock('landscape'); } catch (e) { /* not supported (desktop, iOS) */ }
    $('rotateHint').hidden = true;
  }
  $('landscapeBtn').onclick = () => { goLandscape(); $('settingsDlg').close(); };
  $('rotateGo').onclick = () => goLandscape();
  $('rotateDismiss').onclick = () => { $('rotateHint').hidden = true; settings.rotateHintSeen = true; saveSettings(); };
  const portraitMQ = matchMedia('(orientation: portrait) and (max-width: 760px)');
  const updateRotateHint = () => { $('rotateHint').hidden = !(portraitMQ.matches && !settings.rotateHintSeen); };
  portraitMQ.addEventListener ? portraitMQ.addEventListener('change', updateRotateHint) : portraitMQ.addListener(updateRotateHint);
  updateRotateHint();

  /* =========================================================
     Views
     ========================================================= */
  function showView(v) {
    if (v === view) return;
    if (v === 'garage' && race && race.phase !== 'pre' && race.phase !== 'done') pause();
    view = v;
    $('race-view').hidden = v !== 'race'; $('garage-view').hidden = v !== 'garage';
    document.querySelectorAll('.nav').forEach(b => { if (b.dataset.view === v) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current'); });
    document.body.dataset.view = v;
    if (v === 'race') {
      refreshSelectors();
      if (!race || race.phase === 'pre' || (race.phase === 'done' && screen !== 'results')) newRace(); else startVoices();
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

  // collection list: the transparent sprites prepared from the green-screen renders
  const thumbs = new Map();
  function thumbHTML(c) { return `<img src="art/full/${c.id}.webp" alt="" loading="lazy" decoding="async" width="160" height="70">`; }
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
