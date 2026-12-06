/* Kilometre — fixed-step drag race simulation (shared by both lanes, the garage estimator and the tests).
   SI units throughout. Works in the browser (window.KM) and in Node (module.exports). */
(function (root) {
  'use strict';

  const DT = 1 / 120;                 // physics step
  const R = 0.31;                     // tyre radius, m
  const LIMIT = 7800, IDLE = 900, BOG_FLOOR = 1100;   // LIMIT is the reference ceiling; each car uses its own (voice redline)
  const G = 9.81, RHO = 1.2, CRR = 0.013;
  const RPM2W = Math.PI / 30;         // rpm -> rad/s
  const CLUTCH_TIME = 0.30;           // s to fully blend the clutch in on launch
  const CLUTCH_CAP = 1.6;             // clutch capacity as a multiple of peak engine torque
  const KINETIC = 0.8;               // grip retained while the tyres are spinning
  const TRACK_PREP = 1.3;             // prepared drag-strip surface multiplies tyre grip
  const TURBO_GAIN = 0.55;            // extra torque per bar of boost
  const REV_RATE = 3000;              // rpm/s while holding throttle on the line
  const SPLITS = [['ft60', 18.288], ['m400', 400], ['m800', 800], ['m1000', 1000]];
  const FINISH = 1000;

  // Normalised full-throttle torque curve, sampled across RPM.
  const CURVE_RPM = [800, 1500, 2500, 3500, 4500, 5500, 6500, 7200, 7800];
  const CURVE_T = [0.50, 0.62, 0.76, 0.88, 0.97, 1.00, 0.95, 0.88, 0.80];
  function curve(rpm) {
    if (rpm <= CURVE_RPM[0]) return CURVE_T[0];
    for (let i = 1; i < CURVE_RPM.length; i++) {
      if (rpm <= CURVE_RPM[i]) {
        const f = (rpm - CURVE_RPM[i - 1]) / (CURVE_RPM[i] - CURVE_RPM[i - 1]);
        return CURVE_T[i - 1] + f * (CURVE_T[i] - CURVE_T[i - 1]);
      }
    }
    return CURVE_T[CURVE_T.length - 1];
  }
  // Per-car curve: the reference shape is stretched to the engine's own rev ceiling.
  const curveFor = (spec, rpm) => curve(rpm * LIMIT / spec.limit);
  const carLimit = car => Math.min(9500, Math.max(5800, (car.voice && car.voice.redline) || LIMIT));
  const factoryBoost = car => { const b = (car.voice && car.voice.boostBar) || 0; return b > 0 ? Math.round(Math.min(1.6, Math.max(0.2, b)) * 20) / 20 : 0; };

  const smooth = (e0, e1, x) => { const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0))); return t * t * (3 - 2 * t); };
  const boostBlend = rpm => smooth(3200, 4500, rpm);

  const OPTIONS = {
    intake: [{ id: 0, name: 'Stock', mul: 1 }, { id: 1, name: 'Street', mul: 1.02 }, { id: 2, name: 'Race', mul: 1.04 }],
    exhaust: [{ id: 0, name: 'Stock', mul: 1 }, { id: 1, name: 'Street', mul: 1.02 }, { id: 2, name: 'Race', mul: 1.04 }],
    tyres: { street: { name: 'Street', mu: 0.95 }, semi: { name: 'Semi-slick', mu: 1.15 }, drag: { name: 'Drag radial', mu: 1.4 } },
    weight: [{ id: 0, name: 'Stock', cut: 0 }, { id: 1, name: 'Stage 1', cut: 0.05 }, { id: 2, name: 'Stage 2', cut: 0.10 }],
    trans: { street: { name: 'Street', shift: 0.300 }, sport: { name: 'Sport', shift: 0.210 }, race: { name: 'Race', shift: 0.120 } },
    rims: ['stock', 'six-spoke', 'classic', 'split', 'mesh', 'disc']
  };
  const STOCK_GEARS = [3.10, 2.05, 1.45, 1.10, 0.90, 0.76];
  const CDA = { h: 0.66, s: 0.68, c: 0.62, f: 0.60, m: 0.58, r: 0.64, v: 0.95, w: 0.72, u: 0.92 };
  const EFF = { FWD: 0.88, RWD: 0.86, AWD: 0.80 };

  const round2 = v => Math.round(v * 100) / 100;
  const snap = (v, step, lo, hi) => Math.min(hi, Math.max(lo, Math.round(v / step) * step));

  function stockFinalDrive(car) {
    return car.hp < 90 ? 4.15 : car.hp < 160 ? 4.05 : car.hp < 240 ? 3.90 : 3.70;
  }
  function stockLook(car) {
    // paint null = the card's factory paint; rim 'stock' = the photographed wheel
    return { paint: null, rimColor: '#c8ccd0', rim: 'stock', kit: 'stock', wing: false, low: false, stripe: false, stripeColor: '#f2f2ea' };
  }
  function stockBuild(car) {
    const fb = factoryBoost(car);
    return { intake: 0, exhaust: 0, turbo: fb > 0, boost: fb > 0 ? round2(snap(fb, 0.05, 0.2, 1.6)) : 0.8, tyres: 'street', weight: 0, trans: 'street', fd: stockFinalDrive(car), gears: STOCK_GEARS.slice(), launch: 4000, look: stockLook(car) };
  }

  // Quick builds (seeded on first run). The stock entry always stays behind them.
  const PRESETS = {
    'perodua-myvi-se': { label: 'Street Myvi', patch: { intake: 1, exhaust: 1, tyres: 'semi', fd: 4.55, launch: 4300, look: { paint: '#e8e4d8', rim: 'split', rimColor: '#2b2f33', low: true, stripe: true } } },
    'proton-satria-gti': { label: 'Turbo Satria', patch: { turbo: true, boost: 1.0, tyres: "drag", intake: 1, exhaust: 1, launch: 4500, look: { paint: '#fa773e', rim: 'mesh', kit: 'wide', wing: true } } },
    'nissan-skyline-gt-r-r34': { label: 'Long-legged R34', patch: { trans: 'sport', fd: 3.55, gears: [3.05, 1.98, 1.42, 1.10, 0.90, 0.76], launch: 4500, look: { kit: 'wide', rim: 'six-spoke', rimColor: '#d9b64a' } } }
  };
  function presetBuild(car) {
    const p = PRESETS[car.id]; if (!p) return null;
    const b = stockBuild(car);
    Object.assign(b, p.patch, { look: Object.assign(stockLook(car), p.patch.look || {}) });
    if (p.patch.gears) b.gears = p.patch.gears.slice();
    return normalizeBuild(car, b);
  }

  const hex = (v, d) => (typeof v === 'string' && /^#[\da-f]{6}$/i.test(v)) ? v.toLowerCase() : d;
  function normalizeBuild(car, raw) {
    const s = stockBuild(car), b = raw || {};
    const look = Object.assign({}, s.look, b.look || {});
    const gears = Array.isArray(b.gears) && b.gears.length === 6 && b.gears.every(g => isFinite(g) && g > 0) ? b.gears.map(round2) : s.gears;
    return {
      intake: [0, 1, 2].includes(b.intake) ? b.intake : 0,
      exhaust: [0, 1, 2].includes(b.exhaust) ? b.exhaust : 0,
      turbo: factoryBoost(car) > 0 ? true : !!b.turbo,
      boost: isFinite(b.boost) ? round2(snap(+b.boost, 0.05, 0.2, 1.6)) : s.boost,
      tyres: OPTIONS.tyres[b.tyres] ? b.tyres : 'street',
      weight: [0, 1, 2].includes(b.weight) ? b.weight : 0,
      trans: OPTIONS.trans[b.trans] ? b.trans : 'street',
      fd: isFinite(b.fd) ? round2(snap(+b.fd, 0.05, 3, 5)) : s.fd,
      gears,
      launch: isFinite(b.launch) ? snap(+b.launch, 100, 2000, 6500) : s.launch,
      look: {
        paint: hex(look.paint, null), rimColor: hex(look.rimColor, s.look.rimColor),
        rim: OPTIONS.rims.includes(look.rim) ? look.rim : 'stock', kit: look.kit === 'wide' ? 'wide' : 'stock',
        wing: !!look.wing, low: !!look.low, stripe: !!look.stripe, stripeColor: hex(look.stripeColor, s.look.stripeColor)
      }
    };
  }

  // Returns null when ratios are valid, else a human explanation.
  function validateGears(gears) {
    for (let i = 0; i < 6; i++) {
      const g = gears[i];
      if (!isFinite(g) || g < 0.5 || g > 5) return `Gear ${i + 1} needs a ratio between 0.50 and 5.00.`;
    }
    for (let i = 1; i < 6; i++) {
      if (gears[i] >= gears[i - 1]) return `Gear ${i + 1} (${gears[i].toFixed(2)}) overlaps gear ${i} (${gears[i - 1].toFixed(2)}). Each gear must be taller — a lower ratio — than the one before it.`;
    }
    return null;
  }

  function computeSpec(car, rawBuild) {
    const b = normalizeBuild(car, rawBuild);
    const fb = factoryBoost(car), kit = b.turbo && fb === 0;
    const mass = car.kg * (1 - OPTIONS.weight[b.weight].cut) + (kit ? 18 : 0);
    const spec = {
      car, build: b, mass, limit: carLimit(car), factoryBoost: fb, turboKit: kit,
      tScale: 1,
      torqueMul: OPTIONS.intake[b.intake].mul * OPTIONS.exhaust[b.exhaust].mul,
      turbo: b.turbo, boost: b.turbo ? b.boost : 0,
      mu: OPTIONS.tyres[b.tyres].mu,
      shiftTime: OPTIONS.trans[b.trans].shift,
      fd: b.fd, gears: b.gears.slice(), launch: b.launch,
      cdA: CDA[car.body] || 0.68,
      drive: car.drive, eff: EFF[car.drive] || 0.86,
      frontFrac: car.drive === 'FWD' ? 0.61 : car.body === 'm' ? 0.42 : car.body === 'r' ? 0.5 : 0.53,
      hL: car.body === "v" || car.body === "u" ? 0.24 : 0.18,
      Ie: 0.10 + car.hp * 0.00035,
      mw: (car.drive === 'AWD' ? 4 : 2) * 1.1 / (R * R)
    };
    // Scale the curve so the stock engine (factory boost included) makes its rated hp.
    { let m = 0; const ref = { limit: spec.limit, tScale: 1, torqueMul: 1 };
      for (let r = 800; r <= spec.limit; r += 5) m = Math.max(m, engineTorque(ref, r, fb * boostBlend(r)) * r * RPM2W);
      spec.tScale = car.hp * 745.7 / m; }
    // Peak torque, power and optimal shift points (with steady-state boost).
    let tPk = 0, pPk = 0, pRpm = 0;
    for (let r = 1000; r <= spec.limit; r += 10) {
      const t = engineTorque(spec, r, spec.boost * boostBlend(r));
      tPk = Math.max(tPk, t); if (t * r * RPM2W > pPk) { pPk = t * r * RPM2W; pRpm = r; }
    }
    spec.tPeak = tPk; spec.power = pPk; spec.hp = pPk / 745.7; spec.powerRpm = pRpm;
    spec.shiftPoints = [];
    for (let g = 0; g < 5; g++) {
      const ratio = spec.gears[g + 1] / spec.gears[g];
      let sp = spec.limit - 150;
      for (let r = 3500; r <= spec.limit - 150; r += 25) {
        const fNow = engineTorque(spec, r, spec.boost * boostBlend(r)) * spec.gears[g];
        const r2 = r * ratio;
        const fNext = engineTorque(spec, r2, spec.boost * boostBlend(r2)) * spec.gears[g + 1];
        if (fNext >= fNow) { sp = r; break; }
      }
      spec.shiftPoints.push(sp);
    }
    spec.gearSpeeds = spec.gears.map(g => spec.limit / (g * spec.fd) * RPM2W * R * 3.6);
    // road speed at each shift point (a shorter final drive shifts sooner, at lower speed)
    spec.shiftSpeeds = spec.shiftPoints.map((sp, g) => sp / (spec.gears[g] * spec.fd) * RPM2W * R * 3.6);
    return spec;
  }
  function engineTorque(spec, rpm, boostNow) {
    return curveFor(spec, rpm) * spec.tScale * spec.torqueMul * (1 + TURBO_GAIN * boostNow);
  }

  // Deterministic RNG.
  function rng(seed) {
    let a = seed >>> 0;
    const next = () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
    next.gauss = () => { const u = Math.max(1e-9, next()), v = next(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); };
    return next;
  }

  /* ---------- one lane ---------- */
  class Lane {
    constructor(spec, opts = {}) {
      this.spec = spec; this.ai = opts.ai || null; this.autoShift = !!opts.autoShift;
      this.launchTarget = Math.min(spec.limit - 400, opts.launchTarget || spec.launch);
      this.x = 0; this.v = 0; this.vw = 0; this.a = 0; this.rpm = IDLE; this.gear = 1;
      this.held = false; this.launched = false; this.launchT = null; this.runT = 0;
      this.clutch = 0; this.locked = false; this.slipping = false;
      this.shiftT = 0; this.shiftFrom = 0; this.cut = false; this.boostNow = 0; this.throttle = 0;
      this.wheelAngle = 0; this.finished = false; this.dns = false; this.red = false; this.reaction = null;
      this.splits = {}; this.splitV = {}; this.finishSpeed = null;
      this.egt = 380; this.iat = 33; this.afr = 14.7; this.shifts = 0; this.limiterTicks = 0; this.spinTicks = 0;
    }
    launch(t) { this.launched = true; this.launchT = t; this.held = false; this.clutch = 0; this.locked = false; this.gear = 1; this.runT = 0; }
    shift() {
      if (!this.launched || this.finished || this.gear >= 6 || this.shiftT > 0) return false;
      this.gear++; this.shiftT = this.spec.shiftTime; this.shiftFrom = this.rpm; this.shifts++;
      return true;
    }
    groundRpmNext() { return this.gear < 6 ? (this.v / R) * this.spec.gears[this.gear] * this.spec.fd / RPM2W : 0; }
    get spinning() { return this.slipping && this.vw - this.v > 1.5; }
    get shiftPoint() { return this.gear < 6 ? this.spec.shiftPoints[this.gear - 1] : null; }

    step(dt) {
      const s = this.spec, m = s.mass;
      // --- on the line ---
      if (!this.launched) {
        this.v = 0; this.vw = 0; this.a = 0;
        if (this.held) {
          if (this.rpm < this.launchTarget + 60) this.rpm = Math.min(this.launchTarget + 60, this.rpm + REV_RATE * dt);
          if (this.rpm >= this.launchTarget + 60) this.rpm -= 200; // launch-control limiter bounce
          this.throttle = 0.5;
        } else { this.rpm = Math.max(IDLE, this.rpm - 4000 * dt); this.throttle = 0; }
        this.updateBoost(dt); this.updateSensors(dt);
        return;
      }
      this.runT += dt;
      const G_ = s.gears[this.gear - 1] * s.fd;
      if (this.rpm >= s.limit) this.cut = true; else if (this.rpm < s.limit - 200) this.cut = false;
      let throttle = (this.finished || this.cut || this.shiftT > 0) ? 0 : 1;
      this.throttle = throttle;
      this.updateBoost(dt);
      const Te = throttle ? engineTorque(s, this.rpm, this.boostNow) : -(6 + this.rpm * 0.004);
      const v = this.v, Fres = (v > 0.01 ? CRR * m * G : 0) + 0.5 * RHO * s.cdA * v * v;
      // driven-axle load with longitudinal weight transfer
      const transfer = m * this.a * s.hL;
      let N = s.drive === 'AWD' ? m * G : s.drive === 'FWD' ? m * G * s.frontFrac - transfer : m * G * (1 - s.frontFrac) + transfer;
      N = Math.max(0.2 * m * G, N);
      const Fgrip = s.mu * TRACK_PREP * N;
      let a, aw;
      const tyre = (Fd, mr) => {
        let Ft = (Fd * m + mr * Fres) / (m + mr);
        if (!this.slipping && Ft > Fgrip) this.slipping = true;
        if (this.slipping) { // friction falls from peak toward the kinetic level as slip speed grows
          Ft = Fgrip * (KINETIC + (1 - KINETIC) * Math.exp(-(this.vw - v) / Math.max(3, v) / 0.25));
          a = (Ft - Fres) / m; aw = (Fd - Ft) / mr;
        }
        else { a = (Ft - Fres) / m; aw = a; }
      };

      if (this.finished) {
        a = -Math.min(7 + Fres / m, v / dt); aw = a; this.slipping = false;
        this.rpm = Math.max(IDLE, this.rpm - 2500 * dt);
      } else if (this.shiftT > 0) {
        a = -Fres / m; aw = a; this.slipping = false; this.vw = v;
        const target = Math.max(BOG_FLOOR, (v / R) * G_ / RPM2W);
        const p = 1 - Math.max(0, this.shiftT - dt) / s.shiftTime;
        this.rpm = this.shiftFrom + (target - this.shiftFrom) * p;
      } else if (!this.locked) {
        this.clutch = Math.min(1, this.clutch + dt / CLUTCH_TIME);
        const wE = this.rpm * RPM2W, wIn = (this.vw / R) * G_;
        let Tc = wE > wIn ? this.clutch * CLUTCH_CAP * s.tPeak : 0;
        if (this.rpm <= BOG_FLOOR) Tc = Math.min(Tc, Math.max(0, Te)); // driver feathers instead of stalling
        tyre(Tc * G_ * s.eff / R, s.mw);
        this.rpm = Math.max(BOG_FLOOR, this.rpm + (Te - Tc) / s.Ie * dt / RPM2W);
      } else {
        tyre(Te * G_ * s.eff / R, s.Ie * G_ * G_ / (R * R) + s.mw);
      }

      // integrate
      const vNew = Math.max(0, v + a * dt);
      let vwNew = this.vw + aw * dt;
      if (this.slipping && vwNew <= vNew) this.slipping = false;
      if (!this.slipping) vwNew = vNew;
      const xPrev = this.x, tPrev = this.runT - dt;
      this.x += (v + vNew) / 2 * dt;
      this.a = (vNew - v) / dt; this.v = vNew; this.vw = vwNew;
      this.wheelAngle += vwNew / R * dt;
      if (this.shiftT > 0) { this.shiftT = Math.max(0, this.shiftT - dt); if (this.shiftT === 0) { this.locked = true; this.clutch = 1; } }
      if (this.locked && !this.finished && this.shiftT === 0) this.rpm = Math.max(BOG_FLOOR * 0.8, (vwNew / R) * G_ / RPM2W);
      else if (!this.locked && !this.finished && (vwNew / R) * G_ >= this.rpm * RPM2W) { this.locked = true; this.rpm = (vwNew / R) * G_ / RPM2W; }
      if (this.cut) this.limiterTicks++;
      if (this.slipping && vwNew - vNew > 0.5) this.spinTicks++;

      // interpolated line crossings
      if (!this.finished) {
        for (const [k, d] of SPLITS) {
          if (this.splits[k] == null && xPrev < d && this.x >= d) {
            const f = (d - xPrev) / (this.x - xPrev);
            this.splits[k] = tPrev + f * dt; this.splitV[k] = (v + f * (vNew - v)) * 3.6;
          }
        }
        if (this.splits.m1000 != null) { this.finished = true; this.finishSpeed = this.splitV.m1000; }
      }
      this.updateSensors(dt);
    }
    updateBoost(dt) {
      const target = this.spec.turbo ? this.spec.boost * boostBlend(this.rpm) * (this.throttle > 0 ? Math.min(1, this.throttle * 1.6) : 0) : 0;
      this.boostNow += (target - this.boostNow) * Math.min(1, dt / 0.15);
    }
    updateSensors(dt) {
      const load = this.throttle, r = this.rpm / this.spec.limit;
      const egtT = 380 + 470 * load * (0.35 + 0.65 * Math.min(1, this.rpm / this.spec.limit)) + 60 * this.boostNow;
      const iatT = 32 + (this.spec.turbo ? 22 * this.boostNow : 4 * load * r);
      const afrT = load === 0 ? (this.launched ? 15.8 : 14.7) : 13.4 - 1.6 * load * r - 0.9 * this.boostNow;
      this.egt += (egtT - this.egt) * Math.min(1, dt / 0.8);
      this.iat += (iatT - this.iat) * Math.min(1, dt / 2.5);
      this.afr += (afrT - this.afr) * Math.min(1, dt / 0.12);
    }
    snapshot() { return { x: this.x, v: this.v, vw: this.vw, rpm: this.rpm, wheelAngle: this.wheelAngle, a: this.a, boost: this.boostNow }; }
  }

  /* ---------- AI driver ---------- */
  const DIFFICULTY = {
    easy: { name: 'Easy', react: [0.30, 0.06, 0.19], shiftSd: 450, shiftBias: -300, launchSd: 700 },
    medium: { name: 'Medium', react: [0.21, 0.04, 0.13], shiftSd: 220, shiftBias: -90, launchSd: 350 },
    hard: { name: 'Hard', react: [0.145, 0.022, 0.10], shiftSd: 80, shiftBias: 0, launchSd: 120 }
  };
  function makeAI(spec, difficulty, rand) {
    const d = DIFFICULTY[difficulty] || DIFFICULTY.medium;
    const reaction = Math.max(d.react[2], d.react[0] + rand.gauss() * d.react[1]);
    const shiftAt = spec.shiftPoints.map(sp => Math.min(spec.limit - 20, Math.max(3500, sp + d.shiftBias + rand.gauss() * d.shiftSd)));
    const launchTarget = Math.round(Math.min(6800, Math.max(2000, spec.launch + rand.gauss() * d.launchSd)));
    return { reaction, shiftAt, launchTarget, difficulty };
  }

  /* ---------- a race between two lanes ---------- */
  class Race {
    constructor(cfg) {
      this.seed = cfg.seed >>> 0; this.rand = rng(this.seed);
      this.difficulty = cfg.difficulty || 'medium';
      const ps = computeSpec(cfg.player.car, cfg.player.build), os = computeSpec(cfg.opponent.car, cfg.opponent.build);
      const ai = makeAI(os, this.difficulty, this.rand);
      this.lanes = [new Lane(ps, { autoShift: cfg.autoShift }), new Lane(os, { ai, launchTarget: ai.launchTarget })];
      this.player = this.lanes[0]; this.opponent = this.lanes[1];
      this.tick = 0; this.phase = 'pre'; this.inputs = []; this.tree = null; this.events = [];
      this.prev = this.lanes.map(l => l.snapshot());
    }
    get t() { return this.tick * DT; }
    input(type, simT) { this.inputs.push({ type, t: simT == null ? this.t : simT }); }

    stage() {
      const delayTicks = Math.round((1.2 + this.rand() * 1.0) / DT), gap = Math.round(0.4 / DT);
      const a0 = this.tick + delayTicks;
      this.tree = { stage: this.t, amber: [a0, a0 + gap, a0 + 2 * gap].map(k => k * DT), green: (a0 + 3 * gap) * DT };
      this.phase = 'staged'; this.opponent.held = true; this.events.push({ t: this.t, type: 'stage' });
    }
    unstage() {
      this.phase = 'pre'; this.tree = null; this.player.held = false; this.opponent.held = false;
      this.events.push({ t: this.t, type: 'unstage' });
    }
    applyInput(ev) {
      const p = this.player;
      if (ev.type === 'down') {
        if (this.phase === 'pre') { this.stage(); p.held = true; return; }
        if (!p.launched && !p.dns) { p.held = true; return; }
        if (p.launched && !p.finished && p.shift()) this.events.push({ t: this.t, type: 'shift', lane: 0, gear: p.gear });
      } else if (ev.type === 'up' || ev.type === 'cancel') {
        if (p.launched || !p.held) return;
        if (this.phase === 'staged' && this.t < this.tree.amber[0]) { this.unstage(); return; }
        if (ev.type === 'cancel') { p.held = false; return; }
        this.launchLane(p);
      }
    }
    launchLane(l) {
      l.launch(this.t);
      l.reaction = this.t - this.tree.green;
      if (l.reaction < 0) { l.red = true; this.events.push({ t: this.t, type: 'red', lane: this.lanes.indexOf(l) }); }
      if (this.phase === 'staged') this.phase = 'racing';
    }
    step() {
      const tEnd = this.t + DT;
      while (this.inputs.length && this.inputs[0].t < tEnd) this.applyInput(this.inputs.shift());
      if (this.tree) {
        const o = this.opponent;
        if (!o.launched && this.t >= this.tree.green + o.ai.reaction - 1e-9) this.launchLane(o);
        const p = this.player;
        if (!p.launched && !p.dns && this.t > this.tree.green + 15) { p.dns = true; p.held = false; }
      }
      for (const l of this.lanes) {
        if (l.launched && !l.finished && l.shiftT === 0 && l.locked && l.gear < 6) {
          const at = l.ai ? l.ai.shiftAt[l.gear - 1] : l.autoShift ? l.shiftPoint : null;
          if (at != null && l.rpm >= at && (!l.spinning || l.groundRpmNext() > 0.55 * l.spec.limit)) l.shift();
        }
      }
      this.prev = this.lanes.map(l => l.snapshot());
      for (const l of this.lanes) l.step(DT);
      this.tick++;
      if (this.phase === 'racing' && this.lanes.every(l => l.finished || l.dns)) { this.phase = 'done'; this.events.push({ t: this.t, type: 'done' }); }
    }
    // Advance until simulated time reaches simT. Returns interpolation alpha for drawing.
    advanceTo(simT, maxTicks = 600) {
      let n = 0;
      while ((this.tick + 1) * DT <= simT + 1e-9 && n < maxTicks) { this.step(); n++; }
      return Math.min(1, Math.max(0, (simT - this.t) / DT)); // draw lerp(prev, current, alpha)
    }
    // Run the race to completion without input (after the player has finished).
    fastForward(limit = 120) { const end = this.t + limit; while (this.phase !== 'done' && this.t < end) this.step(); }

    results() {
      const lanes = this.lanes.map((l, i) => ({
        lane: i, car: l.spec.car, red: l.red, dns: l.dns, reaction: l.reaction,
        splits: Object.assign({}, l.splits), finishSpeed: l.finishSpeed, et: l.splits.m1000 ?? null,
        crossing: l.splits.m1000 != null ? l.reaction + l.splits.m1000 : Infinity
      }));
      const [a, b] = lanes;
      let outcome, winner = null;
      const foulA = a.red || a.dns, foulB = b.red || b.dns;
      if (foulA && foulB) outcome = 'double-foul';
      else if (foulA) { outcome = 'foul'; winner = 1; }
      else if (foulB) { outcome = 'foul'; winner = 0; }
      else if (Math.abs(a.crossing - b.crossing) < 0.0005) outcome = 'tie';
      else { outcome = 'win'; winner = a.crossing < b.crossing ? 0 : 1; }
      return { outcome, winner, lanes, margin: isFinite(a.crossing) && isFinite(b.crossing) ? Math.abs(a.crossing - b.crossing) : null };
    }
  }

  // Theoretical run for the garage: launch at the build's target with zero reaction and ideal shifts.
  function soloRun(car, build) {
    const spec = computeSpec(car, build);
    const l = new Lane(spec, { autoShift: true });
    l.held = true; l.rpm = spec.launch; l.launch(0);
    for (let i = 0; i < 120 * 120 && !l.finished; i++) {
      if (l.shiftT === 0 && l.locked && l.gear < 6 && l.rpm >= l.shiftPoint && (!l.spinning || l.groundRpmNext() > 0.55 * l.spec.limit)) l.shift();
      l.step(DT);
    }
    return { splits: l.splits, finishSpeed: l.finishSpeed, spin: l.spinTicks * DT, spec };
  }

  const KM = { DT, R, LIMIT, IDLE, FINISH, SPLITS, OPTIONS, PRESETS, DIFFICULTY, STOCK_GEARS, carLimit, factoryBoost,
    curve, computeSpec, engineTorque, boostBlend, stockBuild, stockLook, presetBuild, normalizeBuild, validateGears, rng, Lane, Race, soloRun };
  if (typeof module !== 'undefined' && module.exports) module.exports = KM; else root.KM = KM;
})(typeof window !== 'undefined' ? window : globalThis);
