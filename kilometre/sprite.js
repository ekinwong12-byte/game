/* Kilometre — layered car sprites.
   Each art/<id>.webp atlas holds [body | paint shade | rear wheel | front wheel] (tools/prepare_art.py).
   compose() rebuilds a customised car from those layers: paint is recoloured from the shade layer so
   reflections and shading survive, stripes follow the same shading, rims are redrawn inside the
   photographed tyre, and the wing / wide-kit flares are drawn to each car's measured geometry.
   The garage preview, the list and the race all use this one composite. */
(function () {
  'use strict';
  const ART = window.KM_ART || {};
  const DEFAULT_RIM = '#c8ccd0';
  const atlasCache = new Map(), compCache = new Map();
  let canvasOK = null; // false when the page runs from file:// (canvas pixels are tainted)

  /* ---------- colour: sRGB <-> 8-bit Lab, matching OpenCV's COLOR_RGB2LAB ---------- */
  const lin = c => { c /= 255; return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); };
  const gam = c => { c = c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055; return Math.max(0, Math.min(255, Math.round(c * 255))); };
  const f = t => t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116;
  const fi = t => { const c = t * t * t; return c > 0.008856 ? c : (t - 16 / 116) / 7.787; };
  function rgb2lab(r, g, b) {
    r = lin(r); g = lin(g); b = lin(b);
    const X = (0.412453 * r + 0.357580 * g + 0.180423 * b) / 0.950456, Y = 0.212671 * r + 0.715160 * g + 0.072169 * b, Z = (0.019334 * r + 0.119193 * g + 0.950227 * b) / 1.088754;
    const L = Y > 0.008856 ? 116 * Math.cbrt(Y) - 16 : 903.3 * Y;
    return [L * 255 / 100, 500 * (f(X) - f(Y)) + 128, 200 * (f(Y) - f(Z)) + 128];
  }
  function lab2rgb(L, a, b) {
    L = L * 100 / 255; a -= 128; b -= 128;
    const fy = (L + 16) / 116, X = fi(fy + a / 500) * 0.950456, Y = fi(fy), Z = fi(fy - b / 200) * 1.088754;
    return [gam(3.240479 * X - 1.537150 * Y - 0.498535 * Z), gam(-0.969256 * X + 1.875992 * Y + 0.041556 * Z), gam(0.055648 * X - 0.204043 * Y + 1.057311 * Z)];
  }
  const hexRgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
  // Same mapping as recolour() in tools/prepare_art.py: keep each pixel's lightness offset from the
  // panel median, rescaled into the new colour's headroom, and fade chroma out in the highlights.
  function paintLUT(hex, Lm) {
    const [tL, ta, tb] = rgb2lab(...hexRgb(hex));
    const lo = Math.min(3, tL / Math.max(Lm, 1)), hi = (255 - tL) / Math.max(255 - Lm, 1), lut = new Uint8ClampedArray(256 * 3);
    for (let s = 0; s < 256; s++) {
      const off = s - 128, Ln = Math.max(0, Math.min(255, tL + (off < 0 ? off * lo : off * hi)));
      const sat = Math.min(1, Math.max(0.15, 1 - Math.max(0, Ln - 200) / 70));
      const [r, g, b] = lab2rgb(Ln, 128 + (ta - 128) * sat, 128 + (tb - 128) * sat);
      lut[s * 3] = r; lut[s * 3 + 1] = g; lut[s * 3 + 2] = b;
    }
    return lut;
  }

  /* ---------- geometry ---------- */
  // Real-world length (m) by body type; kei cars are shorter. Used to scale each sprite to the strip.
  const BODY_LEN = { h: 3.95, s: 4.5, c: 4.35, f: 4.4, m: 4.05, r: 3.95, v: 4.2, w: 4.7, u: 5.0 };
  const lengthOf = car => (car.kg <= 820 && car.body !== 'u') ? 3.4 + Math.max(0, car.kg - 650) / 1000 : (BODY_LEN[car.body] || 4.3);
  function meta(car) { return ART[car.id] || null; }

  function loadAtlas(car) {
    if (!atlasCache.has(car.id)) {
      atlasCache.set(car.id, new Promise((res, rej) => {
        const im = new Image(); im.decoding = 'async';
        im.onload = () => res(im); im.onerror = () => rej(new Error('missing art for ' + car.id));
        im.src = 'art/' + car.id + '.webp';
      }));
    }
    return atlasCache.get(car.id);
  }
  const mk = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); return c; };

  /* ---------- rim designs, drawn inside the photographed tyre ---------- */
  function shadeHex(hex, k) { const c = hexRgb(hex).map(v => Math.max(0, Math.min(255, Math.round(k >= 0 ? v + (255 - v) * k : v * (1 + k))))); return 'rgb(' + c.join(',') + ')'; }
  function drawRim(ctx, cx, cy, R, design, hex) {
    const rr = R * 0.69; // rim radius inside the sidewall
    ctx.save(); ctx.translate(cx, cy);
    // barrel (dark), lip, then the face
    ctx.beginPath(); ctx.arc(0, 0, rr, 0, Math.PI * 2); ctx.fillStyle = '#121416'; ctx.fill();
    const lip = ctx.createLinearGradient(0, -rr, 0, rr); lip.addColorStop(0, shadeHex(hex, 0.55)); lip.addColorStop(0.5, shadeHex(hex, 0.05)); lip.addColorStop(1, shadeHex(hex, -0.45));
    ctx.lineWidth = rr * 0.09; ctx.strokeStyle = lip; ctx.beginPath(); ctx.arc(0, 0, rr * 0.955, 0, Math.PI * 2); ctx.stroke();
    const face = ctx.createLinearGradient(-rr, -rr, rr, rr); face.addColorStop(0, shadeHex(hex, 0.35)); face.addColorStop(0.55, hex); face.addColorStop(1, shadeHex(hex, -0.5));
    ctx.fillStyle = face; ctx.strokeStyle = shadeHex(hex, -0.6); ctx.lineWidth = Math.max(0.6, rr * 0.02);
    const spoke = (n, w0, w1, r0) => {
      for (let i = 0; i < n; i++) {
        const a = i * Math.PI * 2 / n;
        ctx.save(); ctx.rotate(a); ctx.beginPath();
        ctx.moveTo(-w0 * rr, -r0 * rr); ctx.lineTo(-w1 * rr, -rr * 0.9); ctx.lineTo(w1 * rr, -rr * 0.9); ctx.lineTo(w0 * rr, -r0 * rr); ctx.closePath();
        ctx.fill(); ctx.stroke(); ctx.restore();
      }
    };
    if (design === 'six-spoke') spoke(6, 0.11, 0.2, 0.2);
    else if (design === 'classic') spoke(5, 0.13, 0.26, 0.2);
    else if (design === 'split') { for (let k = 0; k < 2; k++) { ctx.save(); ctx.rotate((k ? 1 : -1) * 0.07); spoke(5, 0.05, 0.08, 0.22); ctx.restore(); } }
    else if (design === 'mesh') {
      ctx.save(); ctx.beginPath(); ctx.arc(0, 0, rr * 0.9, 0, Math.PI * 2); ctx.clip();
      ctx.lineWidth = rr * 0.06; ctx.strokeStyle = face;
      for (let i = 0; i < 16; i++) { ctx.save(); ctx.rotate(i * Math.PI / 8); ctx.beginPath(); ctx.moveTo(0, -rr * 0.2); ctx.quadraticCurveTo(rr * 0.35, -rr * 0.55, 0, -rr); ctx.stroke(); ctx.beginPath(); ctx.moveTo(0, -rr * 0.2); ctx.quadraticCurveTo(-rr * 0.35, -rr * 0.55, 0, -rr); ctx.stroke(); ctx.restore(); }
      ctx.restore();
    } else if (design === 'disc') {
      ctx.beginPath(); ctx.arc(0, 0, rr * 0.9, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = 'rgba(0,0,0,.55)';
      for (let i = 0; i < 6; i++) { ctx.beginPath(); ctx.arc(Math.cos(i * Math.PI / 3) * rr * 0.6, Math.sin(i * Math.PI / 3) * rr * 0.6, rr * 0.09, 0, Math.PI * 2); ctx.fill(); }
    }
    // brake disc glimpses + centre cap
    ctx.beginPath(); ctx.arc(0, 0, rr * 0.24, 0, Math.PI * 2); ctx.fillStyle = face; ctx.fill(); ctx.stroke();
    ctx.fillStyle = shadeHex(hex, -0.65);
    for (let i = 0; i < 5; i++) { ctx.beginPath(); ctx.arc(Math.cos(i * 1.2566) * rr * 0.15, Math.sin(i * 1.2566) * rr * 0.15, rr * 0.025, 0, Math.PI * 2); ctx.fill(); }
    ctx.beginPath(); ctx.arc(0, 0, rr * 0.07, 0, Math.PI * 2); ctx.fillStyle = shadeHex(hex, 0.5); ctx.fill();
    ctx.restore();
  }
  // tint the photographed rim (inside the sidewall) toward a finish colour, keeping its shading
  function tintRim(ctx, d, R, hex) {
    const img = ctx.getImageData(0, 0, d, d), px = img.data, rr = R * 0.7, c = d / 2;
    const lut = paintLUT(hex, 150);
    for (let y = 0; y < d; y++) for (let x = 0; x < d; x++) {
      const dist = Math.hypot(x + 0.5 - c, y + 0.5 - c); if (dist > rr) continue;
      const i = (y * d + x) * 4, L = rgb2lab(px[i], px[i + 1], px[i + 2])[0];
      const s = Math.max(0, Math.min(255, Math.round(128 + (L - 150)))), k = Math.min(1, (rr - dist) / 1.5);
      for (let ch = 0; ch < 3; ch++) px[i + ch] = px[i + ch] * (1 - k) + lut[s * 3 + ch] * k;
    }
    ctx.putImageData(img, 0, 0);
  }

  /* ---------- the composite ---------- */
  function key(car, look) { return car.id + JSON.stringify(look || {}); }
  function compose(car, look) {
    const k = key(car, look);
    if (!compCache.has(k)) {
      if (compCache.size > 60) compCache.clear();
      compCache.set(k, loadAtlas(car).then(im => build(car, look || {}, im)));
    }
    return compCache.get(k);
  }
  function build(car, look, im) {
    const M = meta(car), W = M.w, H = M.h, D = M.wheelSize;
    const padT = Math.round(H * 0.22), padX = Math.round(W * 0.04), padB = 2;
    const out = { car, meta: M, padT, padX, cw: W + padX * 2, ch: H + padT + padB, lengthM: lengthOf(car), recoloured: false };
    const body = mk(out.cw, out.ch), bx = body.getContext('2d');
    bx.drawImage(im, 0, 0, W, H, padX, padT, W, H);
    // paint + stripe: per-pixel recolour from the shade layer
    const wantPaint = look.paint && look.paint.toLowerCase() !== M.paint.toLowerCase();
    if (wantPaint || look.stripe) {
      try {
        const sh = mk(W, H), sx = sh.getContext('2d'); sx.drawImage(im, W, 0, W, H, 0, 0, W, H);
        const src = sx.getImageData(0, 0, W, H).data, layer = sx.createImageData(W, H), dst = layer.data;
        const lut = paintLUT(wantPaint ? look.paint : M.paint, M.paintL);
        const slut = look.stripe ? paintLUT(look.stripeColor || '#f2f2ea', M.paintL) : null;
        const wheelTop = Math.min(M.wheels[0][1] - M.wheels[0][2], M.wheels[1][1] - M.wheels[1][2]);
        const sMid = M.belt + (wheelTop - M.belt) * 0.5, sHalf = Math.max(2, H * 0.03);
        for (let y = 0; y < H; y++) {
          const inStripe = slut && Math.abs(y - sMid) < sHalf + 0.5;
          const edge = inStripe ? Math.min(1, sHalf + 0.5 - Math.abs(y - sMid)) : 0;
          for (let x = 0; x < W; x++) {
            const i = (y * W + x) * 4, a = src[i + 3]; if (!a) continue;
            const s = src[i] * 3;
            let r = wantPaint ? lut[s] : -1, g = lut[s + 1], b = lut[s + 2], alpha = wantPaint ? a : 0;
            if (inStripe) {
              const sr = slut[s], sg = slut[s + 1], sb = slut[s + 2];
              if (wantPaint) { r = r * (1 - edge) + sr * edge; g = g * (1 - edge) + sg * edge; b = b * (1 - edge) + sb * edge; }
              else { r = sr; g = sg; b = sb; alpha = a * edge; }
            }
            if (r < 0) continue;
            dst[i] = r; dst[i + 1] = g; dst[i + 2] = b; dst[i + 3] = alpha;
          }
        }
        sx.putImageData(layer, 0, 0);
        bx.drawImage(sh, padX, padT);
        out.recoloured = true; canvasOK = true;
      } catch (e) { canvasOK = false; }
    }
    const paintHex = wantPaint ? look.paint : M.paint;
    // overlay: wing and wide-kit flares (pitch with the body, drawn over the wheels)
    const over = mk(out.cw, out.ch), ox = over.getContext('2d');
    if (look.kit === 'wide') {
      for (const [wx, wy, r] of M.wheels) {
        const cx = wx + padX, cy = wy + padT;
        const g = ox.createLinearGradient(0, cy - r * 1.3, 0, cy); g.addColorStop(0, shadeHex(paintHex, 0.25)); g.addColorStop(0.6, paintHex); g.addColorStop(1, shadeHex(paintHex, -0.45));
        ox.beginPath(); ox.arc(cx, cy, r * 1.24, Math.PI * 1.02, Math.PI * 1.98); ox.arc(cx, cy, r * 1.05, Math.PI * 1.98, Math.PI * 1.02, true); ox.closePath();
        ox.fillStyle = g; ox.fill(); ox.lineWidth = Math.max(1, r * 0.04); ox.strokeStyle = shadeHex(paintHex, -0.6); ox.stroke();
        // flare skirt extension at the arch ends
        ox.fillStyle = shadeHex(paintHex, -0.35);
        ox.fillRect(cx - r * 1.24, cy - r * 0.06, r * 0.2, r * 0.32); ox.fillRect(cx + r * 1.04, cy - r * 0.06, r * 0.2, r * 0.32);
      }
      // side skirt between the flares
      const [rx, ry, rr] = M.wheels[0], [fx] = M.wheels[1];
      const sg = ox.createLinearGradient(0, ry + padT, 0, ry + padT + rr * 0.32); sg.addColorStop(0, shadeHex(paintHex, -0.1)); sg.addColorStop(1, shadeHex(paintHex, -0.6));
      ox.fillStyle = sg; ox.fillRect(rx + padX + rr * 1.2, ry + padT + rr * 0.08, fx - rx - rr * 2.4, rr * 0.24);
    }
    if (look.wing) {
      const [dx, dy] = M.deck, x = dx + padX, y = dy + padT, span = W * 0.17, hgt = H * 0.16, th = Math.max(3, H * 0.04);
      ox.fillStyle = '#1a1e21';
      ox.fillRect(x + span * 0.18, y - hgt, Math.max(2, W * 0.008), hgt + 2); ox.fillRect(x + span * 0.62, y - hgt, Math.max(2, W * 0.008), hgt + 2);
      const fg = ox.createLinearGradient(0, y - hgt - th, 0, y - hgt + th * 0.6); fg.addColorStop(0, '#5a6268'); fg.addColorStop(0.35, '#23282c'); fg.addColorStop(1, '#0e1012');
      ox.fillStyle = fg; ox.beginPath();
      ox.moveTo(x - span * 0.12, y - hgt - th * 0.2); ox.quadraticCurveTo(x + span * 0.4, y - hgt - th * 1.4, x + span * 0.95, y - hgt - th * 0.5);
      ox.lineTo(x + span * 0.95, y - hgt + th * 0.5); ox.quadraticCurveTo(x + span * 0.4, y - hgt, x - span * 0.12, y - hgt + th * 0.6); ox.closePath(); ox.fill();
      ox.fillStyle = shadeHex(paintHex, -0.2); ox.fillRect(x - span * 0.14, y - hgt - th * 0.9, Math.max(2, W * 0.01), th * 1.8); // endplate
    }
    // wheels: photographed tyre, optionally a new rim design and/or finish
    out.wheels = M.wheels.map(([wx, wy, r], i) => {
      const c = mk(D, D), cx = c.getContext('2d');
      cx.drawImage(im, W * 2 + D * i, 0, D, D, 0, 0, D, D);
      const finish = look.rimColor || DEFAULT_RIM;
      if (look.rim && look.rim !== 'stock') drawRim(cx, D / 2, D / 2, r * 1.0, look.rim, finish);
      else if (finish.toLowerCase() !== DEFAULT_RIM) { try { tintRim(cx, D, r, finish); } catch (e) { canvasOK = false; } }
      return { canvas: c, x: wx + padX, y: wy + padT, r, d: D };
    });
    out.body = body; out.over = over;
    out.lowOffset = look.low ? M.wheels[0][2] * 0.14 : 0;
    out.floor = M.floor + padT; out.noseX = W + padX; out.rear = { x: M.wheels[0][0] + padX, y: M.wheels[0][1] + padT }; out.front = { x: M.wheels[1][0] + padX, y: M.wheels[1][1] + padT };
    const url = cv => { try { return cv.toDataURL('image/png'); } catch (e) { canvasOK = false; return null; } };
    out.urls = { body: url(body), over: url(over), wheels: out.wheels.map(w => url(w.canvas)) };
    if (!out.urls.body) out.fallback = 'art/' + car.id + '.webp'; // file:// — show the raw atlas body via a clip
    return out;
  }

  /* ---------- SVG mounting (scene) ---------- */
  const NS = 'http://www.w3.org/2000/svg';
  const el = (n, a) => { const e = document.createElementNS(NS, n); for (const k in a) e.setAttribute(k, a[k]); return e; };
  let clipSeq = 0;
  function imageEl(out, which, w, h, x, y) {
    if (out.urls[which] || which !== 'body') return el('image', { href: out.urls[which] || '', x, y, width: w, height: h, preserveAspectRatio: 'none' });
    // fallback: crop the body out of the atlas with a nested viewport
    const s = el('svg', { x: out.padX, y: out.padT, width: out.meta.w, height: out.meta.h, viewBox: `0 0 ${out.meta.w} ${out.meta.h}`, overflow: 'hidden' });
    s.appendChild(el('image', { href: out.fallback, x: 0, y: 0, width: out.meta.w * 2 + out.meta.wheelSize * 2 }));
    return s;
  }
  // Returns a handle with place(x, baseY, pxPerMetre, wheelAngle, pitchDeg). (x = nose position in scene px)
  function mountSVG(group, out) {
    group.textContent = '';
    const root = el('g', {}), bodyG = el('g', {}), wheelsG = [];
    bodyG.appendChild(imageEl(out, 'body', out.cw, out.ch, 0, 0));
    root.appendChild(bodyG);
    out.wheels.forEach((w, i) => {
      const g = el('g', {}), spin = el('g', {});
      if (out.urls.wheels[i]) spin.appendChild(el('image', { href: out.urls.wheels[i], x: -w.d / 2, y: -w.d / 2, width: w.d, height: w.d }));
      else { const s = el('svg', { x: -w.d / 2, y: -w.d / 2, width: w.d, height: w.d, viewBox: `${out.meta.w * 2 + out.meta.wheelSize * i} 0 ${w.d} ${w.d}`, overflow: 'hidden' }); s.appendChild(el('image', { href: out.fallback, x: 0, y: 0, width: out.meta.w * 2 + out.meta.wheelSize * 2 })); spin.appendChild(s); }
      g.appendChild(spin); root.appendChild(g); wheelsG.push({ g, spin, w });
    });
    const overG = el('g', {}); if (out.urls.over) overG.appendChild(el('image', { href: out.urls.over, x: 0, y: 0, width: out.cw, height: out.ch }));
    root.appendChild(overG);
    group.appendChild(root);
    const lowered = out.lowOffset;
    return {
      out,
      scale(ppm) { return out.lengthM * ppm / out.meta.w; },
      place(noseX, baseY, ppm, wheelAngle, pitch) {
        const s = out.lengthM * ppm / out.meta.w;
        root.setAttribute('transform', `translate(${(noseX - out.noseX * s).toFixed(2)} ${(baseY - out.floor * s).toFixed(2)}) scale(${s.toFixed(4)})`);
        const bt = `translate(0 ${lowered.toFixed(2)}) rotate(${(-pitch).toFixed(2)} ${out.rear.x} ${out.rear.y})`;
        bodyG.setAttribute('transform', bt); overG.setAttribute('transform', bt);
        const deg = (wheelAngle * 180 / Math.PI) % 360;
        for (const wg of wheelsG) { wg.g.setAttribute('transform', `translate(${wg.w.x} ${wg.w.y})`); wg.spin.setAttribute('transform', `rotate(${deg.toFixed(1)})`); }
      },
      // metres from nose to the driven wheel's contact patch (for smoke)
      wheelBack(drive) { const w = drive === 'FWD' ? out.front : out.rear; return (out.noseX - w.x) / out.meta.w * out.lengthM; }
    };
  }

  /* ---------- flat preview (garage + slips): one canvas of the full composite ---------- */
  function drawPreview(canvas, out, angle) {
    const pad = 6, w = out.cw, h = out.ch + pad;
    if (canvas.width !== w) canvas.width = w; if (canvas.height !== h) canvas.height = h;
    const ctx = canvas.getContext('2d'); ctx.clearRect(0, 0, w, h);
    // soft ground shadow
    const g = ctx.createRadialGradient(w / 2, out.floor, 4, w / 2, out.floor, w * 0.5);
    g.addColorStop(0, 'rgba(0,0,0,.45)'); g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.save(); ctx.scale(1, 0.08); ctx.fillStyle = g; ctx.beginPath(); ctx.arc(w / 2, out.floor / 0.08, w * 0.5, 0, Math.PI * 2); ctx.fill(); ctx.restore();
    ctx.drawImage(out.body, 0, out.lowOffset);
    for (const wh of out.wheels) { ctx.save(); ctx.translate(wh.x, wh.y); ctx.rotate(angle || 0); ctx.drawImage(wh.canvas, -wh.d / 2, -wh.d / 2); ctx.restore(); }
    ctx.drawImage(out.over, 0, out.lowOffset);
  }

  window.KMSprite = { compose, mountSVG, drawPreview, lengthOf, paintLUT, rgb2lab, lab2rgb, factoryPaint: car => (meta(car) || {}).paint || '#888888', get canvasOK() { return canvasOK; }, DEFAULT_RIM };
})();
