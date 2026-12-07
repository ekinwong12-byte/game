#!/usr/bin/env python3
"""Prepare race/customisation layers from the flat garage cards.

For every cars/<id>.webp card this writes art/<id>.webp, an RGBA atlas laid out as

    [ body cutout | paint shade mask | rear wheel | front wheel ]

and art/manifest.json (+ art/manifest.js for script loading) with the anchors the game needs:
car bounding box, wheel centres/radii, tyre baseline, rear-deck point for the wing, belt and sill
lines for the stripe, and the factory paint colour.

  body   transparent cutout of the car (wheel discs filled dark so a spinning wheel layer can sit on top)
  paint  grey = paint luminance relative to the median panel (128 = median), alpha = paint mask
  wheel  circular tyre+rim crops, rotated at runtime about their own centre

Two sources are supported:
  *.png  green-screen renders (assets/green/<id>.png): the exact #00FF00 key is removed, a narrow
         green-excess tolerance cleans and despills only the pixels touching the key, so green paint,
         tinted glass, mirrors, antennas and tyre outlines survive. Also writes art/full/<id>.webp,
         the whole transparent sprite, for the garage list.
  *.webp photographed garage cards (cars/<id>.webp): GrabCut cutout (legacy path).

Usage: python3 tools/prepare_art.py <source dir> <out dir> [--only id,id] [--sheet qa.png]
Requires: numpy, pillow, opencv-python-headless.
"""
import json, os, sys, glob
import numpy as np
import cv2
from PIL import Image

def trim_margins(rgb):
    """Remove white letterbox margins some cards carry."""
    g = rgb.mean(axis=2)
    rows = np.where((g < 240).mean(axis=1) > 0.2)[0]
    cols = np.where((g < 240).mean(axis=0) > 0.2)[0]
    rgb = rgb[rows[0]:rows[-1] + 1, cols[0]:cols[-1] + 1]
    # some cards carry a thin dark frame inside the white margin: step inside it
    g = rgb.mean(axis=2); k = 0
    while k < 6 and (abs(g[k, 10:-10].mean() - g[8, 10:-10].mean()) > 6 or abs(g[10:-10, k].mean() - g[10:-10, 8].mean()) > 6): k += 1
    return rgb[k:rgb.shape[0] - k, k:rgb.shape[1] - k] if k else rgb

def caption_top(rgb):
    """y where the caption band starts: lowest rows with dark text strokes in the centre."""
    h, w = rgb.shape[:2]
    g = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY).astype(np.float32)
    band = g[:, int(w * 0.2):int(w * 0.8)]
    bg = cv2.GaussianBlur(band, (0, 0), 6)
    dark = ((bg - band) > 35).mean(axis=1)
    y = h - 1
    # walk up from the bottom through the text rows
    found = False
    for yy in range(h - 1, int(h * 0.7), -1):
        if dark[yy] > 0.01:
            found = True; y = yy
        elif found and yy < y - 6:
            break
    return y - 4 if found else int(h * 0.86)

def background_model(rgb, cap_y):
    """Fit a smooth quadratic background per channel from the card's border bands."""
    h, w = rgb.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    sel = np.zeros((h, w), bool)
    sel[:int(h * 0.1), :] = True
    sel[:int(h * 0.55), :3] = True; sel[:int(h * 0.55), -3:] = True
    sel[cap_y - 6:cap_y, :int(w * 0.04)] = True; sel[cap_y - 6:cap_y, -int(w * 0.04):] = True
    X = np.stack([np.ones(sel.sum()), xx[sel] / w, yy[sel] / h, (xx[sel] / w) ** 2, (yy[sel] / h) ** 2, xx[sel] * yy[sel] / (w * h)], 1)
    Xa = np.stack([np.ones(h * w), xx.ravel() / w, yy.ravel() / h, (xx.ravel() / w) ** 2, (yy.ravel() / h) ** 2, (xx * yy).ravel() / (w * h)], 1)
    out = np.zeros_like(rgb, dtype=np.float32)
    for c in range(3):
        coef, *_ = np.linalg.lstsq(X, rgb[..., c][sel].astype(np.float32), rcond=None)
        out[..., c] = (Xa @ coef).reshape(h, w)
    return out

def tyre_dark(gray, c):
    """Share of dark pixels in the outer ring of a candidate circle (the tyre sidewall)."""
    h, w = gray.shape
    cx, cy, r = float(c[0]), float(c[1]), float(c[2])
    y0, y1, x0, x1 = int(max(0, cy - r)), int(min(h, cy + r + 1)), int(max(0, cx - r)), int(min(w, cx + r + 1))
    yy, xx = np.mgrid[y0:y1, x0:x1]
    d = np.hypot(xx - cx, yy - cy)
    ring = (d > r * 0.78) & (d < r * 0.98)
    if not ring.any():
        return 0.0
    return float((gray[y0:y1, x0:x1][ring] < 70).mean())

def find_wheels(rgb, mask, cap_y):
    h, w = rgb.shape[:2]
    g = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)
    g = cv2.medianBlur(g, 3)
    ys, xs = np.where(mask)
    top, bottom = ys.min(), ys.max()
    left, right = xs.min(), xs.max()
    L = right - left
    rmin, rmax = int(L * 0.055), int(L * 0.11)
    best = None
    for p2 in (30, 24, 18, 14):
        circles = cv2.HoughCircles(g, cv2.HOUGH_GRADIENT, dp=1, minDist=L * 0.3, param1=110, param2=p2, minRadius=rmin, maxRadius=rmax)
        if circles is None: continue
        cs = [c for c in circles[0] if c[1] > top + (bottom - top) * 0.45 and c[1] + c[2] * 0.6 < cap_y]
        # wheels sit inside the body length, never on the bumpers/headlights at either end
        rear = [c for c in cs if left + L * 0.12 < c[0] < left + L * 0.38]
        front = [c for c in cs if left + L * 0.62 < c[0] < left + L * 0.88]
        for a in rear:
            for b in front:
                if not 0.52 < (b[0] - a[0]) / L < 0.74: continue   # plausible wheelbase
                # real wheels have a dark rubber ring; bumper curves and lamps do not
                score = abs(a[1] - b[1]) + abs(a[2] - b[2]) * 2 - (a[2] + b[2]) * 0.3 - 30 * (tyre_dark(g, a) + tyre_dark(g, b))
                if best is None or score < best[0]: best = (score, a, b)
        if best and best[0] < 12: break
    if best is None:
        # fallback: geometry guess from the silhouette
        r = L * 0.085; cy = bottom - r
        return [(left + L * 0.2, cy, r), (left + L * 0.8, cy, r)], False
    _, a, b = best
    r = (a[2] + b[2]) / 2
    # tyres sit on a common floor: align centres to the lower of the two
    cy = max(a[1], b[1])
    return [(float(a[0]), float(cy), float(r)), (float(b[0]), float(cy), float(r))], True

def segment(rgb):
    h, w = rgb.shape[:2]
    cap_y = caption_top(rgb)
    bg = background_model(rgb, cap_y)
    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32)
    lab_bg = cv2.cvtColor(np.clip(bg, 0, 255).astype(np.uint8), cv2.COLOR_RGB2LAB).astype(np.float32)
    d = np.sqrt(((lab - lab_bg) ** 2 * np.array([0.6, 1.4, 1.4])).sum(axis=2))
    # local texture helps light cars on a light backdrop
    edges = cv2.Canny(cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY), 40, 110)
    edge_d = cv2.GaussianBlur(edges.astype(np.float32), (0, 0), 2.0)
    gc = np.full((h, w), cv2.GC_BGD, np.uint8)
    roi = (slice(1, cap_y), slice(0, w))
    gc[roi] = cv2.GC_PR_BGD
    gc[roi][(d[roi] > 14) | (edge_d[roi] > 40)] = cv2.GC_PR_FGD
    gc[roi][d[roi] > 40] = cv2.GC_FGD
    gc[roi][(d[roi] < 4) & (edge_d[roi] < 5)] = cv2.GC_BGD
    bgm, fgm = np.zeros((1, 65), np.float64), np.zeros((1, 65), np.float64)
    cv2.grabCut(rgb[..., ::-1].copy(), gc, None, bgm, fgm, 6, cv2.GC_INIT_WITH_MASK)
    m = ((gc == cv2.GC_FGD) | (gc == cv2.GC_PR_FGD)).astype(np.uint8)
    if m[:max(2, int(h * 0.06))].mean() > 0.3 or m.mean() > 0.6:
        # background model failed (unusual backdrop): seed GrabCut from the car's likely rectangle instead
        gc = np.zeros((h, w), np.uint8); bgm[:] = 0; fgm[:] = 0
        rect = (2, int(h * 0.08), w - 4, cap_y - int(h * 0.08) - 2)
        cv2.grabCut(rgb[..., ::-1].copy(), gc, rect, bgm, fgm, 8, cv2.GC_INIT_WITH_RECT)
        m = ((gc == cv2.GC_FGD) | (gc == cv2.GC_PR_FGD)).astype(np.uint8)
    # biggest component, holes filled
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(m, 8)
    if n > 1:
        k = 1 + np.argmax(stats[1:, cv2.CC_STAT_AREA]); m = (lbl == k).astype(np.uint8)
    wheels, hough = find_wheels(rgb, m.astype(bool), cap_y)
    floor = int(round(max(c[1] + c[2] for c in wheels))) + 1
    # nothing below the tyre contact line; floor shadow between the wheels removed by the background test
    m[floor:, :] = 0
    under = np.zeros_like(m); (rx, ry, rr), (fx, fy, fr) = wheels
    sill = int(ry - rr * 0.15)
    under[sill:floor, int(rx + rr):int(fx - fr)] = 1
    m[(under == 1) & (d < 22) & (lab[..., 0] < lab_bg[..., 0] + 4)] = 0  # shadow: darker, colourless
    # wheel discs are always solid
    yy, xx = np.mgrid[0:h, 0:w]
    for cx, cy, r in wheels:
        m[(xx - cx) ** 2 + (yy - cy) ** 2 <= (r * 1.02) ** 2] = 1
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    filled = m.copy(); ff = np.zeros((h + 2, w + 2), np.uint8); cv2.floodFill(filled, ff, (0, 0), 1)
    m = m | (1 - filled)
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(m, 8)
    if n > 1:
        k = 1 + np.argmax(stats[1:, cv2.CC_STAT_AREA]); m = (lbl == k).astype(np.uint8)
    return m, wheels, hough, lab, cap_y

def window_mask(m, L, Lm, solid, yy, belt, size, spans=True):
    """Windows above the belt line: grow the glass-like pixels (see-through, or lighter than the paint)
    and fill what they enclose, so dark tinted parts of a window stay glass."""
    h, w = m.shape
    seed = (m.astype(bool) & (yy < belt) & (~solid | (L > Lm + 32))).astype(np.uint8)
    k = max(9, int(size * 0.12)) | 1
    glass = cv2.morphologyEx(seed, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k)))
    ff = glass.copy(); pad = np.zeros((h + 2, w + 2), np.uint8)
    cv2.floodFill(ff, pad, (0, 0), 1)
    glass = (glass | (1 - ff)).astype(bool)
    # seats and headrests seen through the glass are solid: everything between the first and last
    # see-through pixel of a row (above the belt) is window or pillar, never body paint
    see = m.astype(bool) & (yy < belt) & ~solid
    see = cv2.morphologyEx(see.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)).astype(bool)
    for y in (range(min(belt, h)) if spans else ()):
        xs = np.where(see[y])[0]
        if len(xs) >= 3:
            glass[y, xs[0]:xs[-1] + 1] = True
    return cv2.dilate(glass.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)

SOLID = None   # fully opaque body pixels of the car being processed (keyed path), used for black paint

def paint_layer(rgb, lab, m, wheels):
    h, w = m.shape
    tinted = False
    ys, xs = np.where(m)
    top = ys.min()
    (rx, ry, rr), (fx, fy, fr) = wheels
    wheel_cy = (ry + fy) / 2
    yy, xx = np.mgrid[0:h, 0:w]
    not_wheel = np.ones((h, w), bool)
    for cx, cy, r in wheels:
        not_wheel &= (xx - cx) ** 2 + (yy - cy) ** 2 > (r * 1.12) ** 2
    # door band between the wheels, below the windows, above the sill
    y0 = int(top + (wheel_cy - top) * 0.55); y1 = int(wheel_cy - rr * 0.45)
    band = np.zeros((h, w), bool); band[y0:y1, int(rx + rr * 1.3):int(fx - fr * 1.3)] = True
    band &= m.astype(bool) & not_wheel
    L, A, B = lab[..., 0], lab[..., 1], lab[..., 2]
    Lm, Am, Bm = np.median(L[band]), np.median(A[band]), np.median(B[band])
    chroma = np.hypot(Am - 128, Bm - 128)
    tol_ab = 10 + chroma * 0.35
    dab = np.hypot(A - Am, B - Bm)
    cand = m.astype(bool) & not_wheel & (dab < tol_ab)
    coloured = chroma > 18 or (chroma > 7 and Lm < 90) or (chroma > 5 and Lm < 60)   # dark purples / greens / maroons are coloured too
    if coloured:      # coloured paint: hue does the work, allow deep shadows and highlights
        hue_m = np.arctan2(Bm - 128, Am - 128); hue = np.arctan2(B - 128, A - 128)
        dh = np.abs(np.angle(np.exp(1j * (hue - hue_m))))
        pc = np.hypot(A - 128, B - 128)
        sheen = m.astype(bool) & not_wheel & (L > Lm) & (dh < 0.6) & (pc > 5)   # desaturated reflections on the panel
        cand = (cand | sheen) & (L > Lm * 0.35) & (L < 252)
        # any pixel that still carries the factory hue is paint, however dark (arch lips, sills, shadowed
        # panels): left out, it shows as a red/pink fringe once the car is repainted a light colour.
        # Lamps are excluded by being far more saturated than the paint.
        in_tyre = np.zeros((h, w), bool)
        for cx, cy, r in wheels:
            in_tyre |= (xx - cx) ** 2 + (yy - cy) ** 2 <= (r * 0.97) ** 2
        tinted = m.astype(bool) & ~in_tyre & (dh < 0.5) & (pc > max(6.0, chroma * 0.22)) & (pc < chroma * 1.7 + 8) & (L < 252)
        cand |= tinted
        if Lm < 35 and chroma < 15:   # near-black green/blue paint: its tinted glass has the same hue, keep windows out
            belt = int(top + (wheel_cy - top) * 0.47)
            solid = SOLID if SOLID is not None else m.astype(bool)
            win = window_mask(m, L, Lm, solid, yy, belt, wheel_cy - top, spans=False)
            cand &= ~win
            tinted = tinted & ~win
    elif Lm >= 55:    # white / silver / grey: any near-neutral body pixel in a wide brightness range.
        # Reflections make silver panels much lighter or darker than the door band and tint them slightly,
        # so a tight window left fenders, bumpers and upper panels unpainted. Above the window line the
        # floor is stricter so the (darker) glass stays glass; black trim stays below the floor.
        pc = np.hypot(A - 128, B - 128)
        belt = int(top + (wheel_cy - top) * 0.47)
        floor_l = np.where(yy < belt, Lm - (25 if Lm >= 90 else 12), Lm - (60 if Lm >= 90 else 35))
        in_tyre = np.zeros((h, w), bool)
        for cx, cy, r in wheels:
            in_tyre |= (xx - cx) ** 2 + (yy - cy) ** 2 <= (r * 0.99) ** 2
        # arch lips sit just outside the tyre: allow them (the tyre itself is dark and below the floor)
        cand = m.astype(bool) & ~in_tyre & (pc < 14 + chroma) & (L > floor_l) & (L < 253)
        tinted = cand & ~not_wheel
    else:             # black / dark grey: luminance window, kept below the glass line
        # Black glass and black paint look alike, so the window line splits the rules.
        # Below it: any near-neutral pixel up to bright reflections (chrome / silver cladding stay out).
        # Above it (roof, pillars, bonnet, boot): only very dark, fully opaque pixels; glass is lighter
        # (interior, haze) or semi-transparent.
        pc = np.hypot(A - 128, B - 128)
        belt = int(top + (wheel_cy - top) * 0.47)
        solid = SOLID if SOLID is not None else m.astype(bool)
        low = m.astype(bool) & not_wheel & (yy >= belt) & (pc < 14 + chroma) & (L < Lm + 80)
        high = m.astype(bool) & solid & (yy < belt) & (pc < 10 + chroma) & (L < Lm + 32)
        high &= ~window_mask(m, L, Lm, solid, yy, belt, wheel_cy - top)
        cand = low | high
    cand = cv2.morphologyEx(cand.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    # keep only regions connected to the door band (drops lights, chrome, glass reflections elsewhere)
    n, lbl = cv2.connectedComponents(cand, 8)
    keep = np.unique(lbl[band & (cand == 1)]); keep = keep[keep > 0]
    pm = np.isin(lbl, keep)
    pm = cv2.morphologyEx(pm.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    # fill small holes (reflection spots, badges); leave big ones (glass) alone
    inv = (1 - pm).astype(np.uint8)
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(inv, 4)
    limit = m.sum() * 0.012
    for k in range(1, n):
        if stats[k, cv2.CC_STAT_AREA] < limit and stats[k, cv2.CC_STAT_LEFT] > 0 and stats[k, cv2.CC_STAT_TOP] > 0:
            pm[lbl == k] = 1
    pm = pm.astype(bool) & m.astype(bool) & (not_wheel | tinted)
    # shade = Lab lightness offset from the median panel (128 = median); recolouring maps it around the new paint
    shade = np.clip(128 + (L - Lm), 0, 255)
    # soften only outwards: inside the mask stays fully painted, so the body outline (whose own alpha already
    # anti-aliases) never mixes new paint with the old colour
    alpha = np.maximum(cv2.GaussianBlur(pm.astype(np.float32), (0, 0), 0.7), pm.astype(np.float32)) * 255
    rgb_med = cv2.cvtColor(np.uint8([[[Lm, Am, Bm]]]), cv2.COLOR_LAB2RGB)[0, 0]
    global lab_med; lab_med = (Lm, Am, Bm)
    belt_y = int(top + (wheel_cy - top) * 0.47)
    return shade.astype(np.uint8), alpha.astype(np.uint8), '#%02x%02x%02x' % tuple(int(v) for v in rgb_med), float(Lm), belt_y, float(chroma)

def rear_deck(m, wheels):
    """Point on the upper body near the tail, for mounting a wing."""
    ys, xs = np.where(m)
    left = xs.min(); (rx, ry, rr) = wheels[0]
    x = int(left + (rx - left) * 0.45)
    col = np.where(m[:, x])[0]
    return (float(x), float(col.min()) if len(col) else float(ry - rr * 2))

def key_green(path):
    """Exact-#00FF00 chroma key with a narrow, edge-only cleanup. Returns (rgb, alpha 0..1)."""
    rgb = np.array(Image.open(path).convert('RGB')).astype(np.int16)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    exact = (r == 0) & (g == 255) & (b == 0)
    alpha = (~exact).astype(np.float32)
    # pixels within 2 px of the key: anti-aliased fringe. Only these get a tolerance.
    ring = cv2.dilate(exact.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool) & ~exact
    mx = np.maximum(r, b)
    excess = (g - mx).astype(np.float32)
    # a fringe pixel is a blend of the car colour and pure green: estimate its green share
    share = np.clip((excess - 28) / (255 - mx + 1e-3), 0, 1)
    fringe = ring & (excess > 28)
    alpha[fringe] = 1 - share[fringe]
    alpha[fringe & (alpha < 0.12)] = 0
    # despill: remove the green cast left on fringe pixels
    out = rgb.copy()
    gg = out[..., 1]; gg[fringe] = np.minimum(gg[fringe], mx[fringe] + 6)
    # Glass: tinted windows show the green backdrop through them (bright, strongly green pixels such as
    # (14,172,12)). Un-mix them as semi-transparent glass over #00FF00. Green paint stays solid: even lime
    # or British-racing-green bodies are far less green-dominant / bright than green seen through glass.
    glass = (excess > 90) & (g > 125) & ~exact
    # pale backdrop through light glass: green-dominant over a neutral (r ~ b) base. Green paint is never
    # neutral underneath (lime has r >> b), so it does not match.
    glass |= (excess > 40) & (np.abs(r - b) < 35) & (g > 140) & ~exact
    glass |= cv2.dilate(glass.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool) & (excess > 45) & ~exact
    t = np.clip(excess / 255.0, 0, 1)                  # share of green coming through
    ga = np.clip(1 - t, 0.22, 1)                       # keep a visible tint
    for c, k in ((0, 0), (1, 255), (2, 0)):
        ch = out[..., c].astype(np.float32)
        ch[glass] = (ch[glass] - (1 - ga[glass]) * k) / ga[glass]
        out[..., c] = np.clip(ch, 0, 255).astype(np.int16)
    mxo, mno = np.maximum(out[..., 0], out[..., 2]), np.minimum(out[..., 0], out[..., 2])
    out[..., 1][glass] = np.clip(out[..., 1][glass], mno[glass], mxo[glass] + 10)   # neutral tint, no magenta
    alpha[glass] = np.minimum(alpha[glass], ga[glass])
    # isolated specks of fringe colour left inside the key (no solid neighbour) go too
    solid = (alpha > 0.99).astype(np.uint8)
    near_solid = cv2.dilate(solid, np.ones((3, 3), np.uint8)).astype(bool)
    alpha[(alpha < 0.99) & ~near_solid & ~glass] = 0
    # final despill: pure-green spill within 4 px of a cutout (mirror gaps, window seals). Painted green
    # (lime, racing green) never passes the ratio test, so it is untouched.
    ro, go, bo = out[..., 0], out[..., 1], out[..., 2]
    mo = np.maximum(ro, bo)
    near_cut = cv2.dilate((alpha < 0.5).astype(np.uint8), np.ones((9, 9), np.uint8)).astype(bool)
    spill = near_cut & (alpha > 0) & (go - mo > 40) & (go > 1.6 * mo + 10)
    go[spill] = mo[spill] + 8
    return np.clip(out, 0, 255).astype(np.uint8), alpha

def bleed_fill(rgb, a):
    """Give transparent pixels the colour of their opaque neighbours. Lossy WebP subsamples chroma, so a
    #00FF00 value hidden under alpha 0 would otherwise bleed green into the cut-out edge."""
    w = a.astype(np.float32)
    acc = rgb.astype(np.float32) * w[..., None]
    out = rgb.astype(np.float32).copy()
    hole = w < 0.999
    for k in (5, 11, 25, 61):
        sw = cv2.blur(w, (k, k))
        sc = cv2.blur(acc, (k, k))
        fill = hole & (sw > 1e-3)
        out[fill] = sc[fill] / sw[fill][:, None]
        hole &= ~fill
    out[hole] = 96
    # keep real (partly transparent) glass colour, only replace the fully keyed pixels
    keep = w > 0
    out[keep] = rgb[keep]
    return np.clip(out, 0, 255).astype(np.uint8)

def wheels_keyed(rgb, m):
    """Hough wheels on the keyed sprite, then seat both tyres on the lowest opaque rows (the track)."""
    h, w = m.shape
    flat = rgb.copy(); flat[~m] = (128, 128, 128)
    wheels, hough = find_wheels(flat, m, h)
    out = []
    for cx, cy, r in wheels:
        x0, x1 = int(max(0, cx - r * 0.5)), int(min(w, cx + r * 0.5))
        rows = np.where(m[:, x0:x1].any(axis=1))[0]
        bottom = float(rows.max() + 1) if len(rows) else cy + r
        cx2, r2 = tyre_from_silhouette(m, cx, r, int(bottom))
        out.append((cx2, bottom - r2, r2))
    # both tyres share a radius (same wheels front and rear) and a common floor
    r = float(np.mean([c[2] for c in out]))
    floor = max(c[1] + c[2] for c in out)
    return [(cx, floor - r, r) for cx, cy, _ in out], hough

def tyre_from_silhouette(m, cx0, r0, bottom):
    """Below the sill only the tyre is solid, so each row's solid run is a chord of the tyre circle.
    A chord of half-width c at height h above the contact point gives r = (c^2 + h^2) / (2h).
    Hough often locks onto the rim instead of the tyre; this measures the real tyre."""
    h_img, w_img = m.shape
    rs, mids = [], []
    for hgt in range(3, int(r0 * 1.6)):
        y = bottom - hgt
        if y < 0:
            break
        row = m[y]
        xs = int(round(cx0))
        if not row[max(0, min(w_img - 1, xs))]:
            near = np.where(row[max(0, xs - int(r0)):min(w_img, xs + int(r0))])[0]
            if not len(near):
                continue
            xs = max(0, xs - int(r0)) + int(near[np.argmin(np.abs(near + max(0, xs - int(r0)) - xs))])
        a = xs
        while a > 0 and row[a - 1]:
            a -= 1
        b = xs
        while b < w_img - 1 and row[b + 1]:
            b += 1
        width = b - a + 1
        if width > r0 * 3.2:      # reached the sill / bumper: the run is no longer just the tyre
            break
        c = width / 2.0
        rs.append((hgt, (c * c + hgt * hgt) / (2.0 * hgt)))
        mids.append((a + b + 1) / 2.0)
    if len(rs) < 3:
        return cx0, r0
    # the contact patch bulges (overestimates) and the arch lip joins higher up (overestimates too):
    # trust the band 0.2r..0.55r above the ground
    band = [v for hgt, v in rs if r0 * 0.2 <= hgt <= r0 * 0.55 * 1.5] or [v for _, v in rs[len(rs) // 2:]]
    r = float(np.percentile(band, 40))
    cx = float(np.median(mids))
    if not (r0 * 0.75 < r < r0 * 1.8):
        return cx0, r0
    return cx, r

def process_keyed(path, out_dir):
    cid = os.path.splitext(os.path.basename(path))[0]
    rgb, a = key_green(path)
    m = a > 0.5
    ys, xs = np.where(a > 0)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    wheels, hough = wheels_keyed(rgb, m)
    # Inside the wheels there is no paint: backdrop seen (in shadow) between spokes is dark green.
    # Key it out there with a wider tolerance and despill the rest of the rim.
    hh, ww = m.shape; yy0, xx0 = np.mgrid[0:hh, 0:ww]
    disc = np.zeros((hh, ww), bool)
    for cx, cy, r in wheels: disc |= (xx0 - cx) ** 2 + (yy0 - cy) ** 2 <= (r * 0.97) ** 2
    ri, gi, bi = (rgb[..., k].astype(np.int16) for k in range(3)); mxi = np.maximum(ri, bi)
    through = disc & (gi - mxi > 14) & (gi > mxi * 1.5 + 4)
    a = a.copy(); a[through] = 0
    rgb = rgb.copy(); g2 = rgb[..., 1].astype(np.int16); g2[disc] = np.minimum(g2[disc], mxi[disc] + 6); rgb[..., 1] = g2.astype(np.uint8)
    m = a > 0.5
    rgb = bleed_fill(rgb, a)
    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32)
    global SOLID
    SOLID = a > 0.98
    shade, palpha, paint_hex, paint_L, belt_y, chroma = paint_layer(rgb, lab, m.astype(np.uint8), wheels)
    SOLID = None
    palpha = (palpha.astype(np.float32) * a).astype(np.uint8)
    h, w = m.shape
    os.makedirs(os.path.join(out_dir, 'full'), exist_ok=True)
    full = np.dstack([rgb, (a * 255).astype(np.uint8)])[y0:y1, x0:x1]
    Image.fromarray(full, 'RGBA').save(os.path.join(out_dir, 'full', cid + '.webp'), 'WEBP', quality=92, alpha_quality=100, method=6)
    body = np.dstack([rgb, (a * 255).astype(np.uint8)])
    yy, xx = np.mgrid[0:h, 0:w]
    r_out = max(c[2] for c in wheels) * 1.04
    d = int(np.ceil(r_out * 2)) + 2
    crops = []
    for cx, cy, r in wheels:
        crop = np.zeros((d, d, 4), np.uint8)
        gy, gx = np.mgrid[0:d, 0:d]
        sx = np.clip((gx - d / 2 + cx).round().astype(int), 0, w - 1)
        sy = np.clip((gy - d / 2 + cy).round().astype(int), 0, h - 1)
        crop[..., :3] = rgb[sy, sx]
        dist = np.hypot(gx + 0.5 - d / 2, gy + 0.5 - d / 2)
        crop[..., 3] = (np.clip(r * 0.97 - dist + 0.5, 0, 1) * a[sy, sx] * 255).astype(np.uint8)
        # the outer ring is tyre sidewall: anything bright there is fender lip or body, which would spin
        lum = crop[..., :3].astype(np.int16).mean(axis=2)
        lip = (dist > r * 0.8) & (lum > 95)
        crop[lip, :3] = (30, 31, 33)
        crops.append(crop)
        # behind the spinning layer: a dark hub disc (shows between spokes, like the real wheel's shadowed barrel)
        well = (xx - cx) ** 2 + (yy - cy) ** 2 <= (r * 0.98) ** 2
        body[well] = (16, 18, 20, 255)
    # extend the box to include the wheel crops (they may poke a pixel past the sprite)
    body = body[y0:y1, x0:x1]
    paint = np.dstack([shade, shade, shade, palpha])[y0:y1, x0:x1]
    bw, bh = x1 - x0, y1 - y0
    H = max(bh, d)
    atlas = np.zeros((H, bw * 2 + d * 2, 4), np.uint8)
    atlas[:bh, :bw] = body; atlas[:bh, bw:bw * 2] = paint
    atlas[:d, bw * 2:bw * 2 + d] = crops[0]; atlas[:d, bw * 2 + d:] = crops[1]
    Image.fromarray(atlas, 'RGBA').save(os.path.join(out_dir, cid + '.webp'), 'WEBP', quality=92, alpha_quality=100, method=6)
    deck = rear_deck(m.astype(np.uint8), wheels)
    rel = lambda x, y: [round(x - x0, 1), round(y - y0, 1)]
    return cid, {
        'w': bw, 'h': bh, 'wheelSize': d,
        'wheels': [rel(cx, cy) + [round(r, 1)] for cx, cy, r in wheels],
        'floor': round(max(c[1] + c[2] for c in wheels) - y0, 1),
        'deck': rel(*deck), 'belt': round(belt_y - y0, 1),
        'paint': paint_hex, 'paintL': round(paint_L, 1), 'lab': [round(float(v), 1) for v in lab_med], 'chroma': round(chroma, 1),
        'paintCover': round(float((paint[..., 3] > 127).sum()) / max(1, (body[..., 3] > 127).sum()), 3),
        'hough': bool(hough), 'source': 'green'
    }

def process(path, out_dir):
    cid = os.path.splitext(os.path.basename(path))[0]
    rgb = np.array(Image.open(path).convert('RGB'))
    rgb = trim_margins(rgb)
    m, wheels, hough, lab, cap_y = segment(rgb)
    h, w = m.shape
    shade, palpha, paint_hex, paint_L, belt_y, chroma = paint_layer(rgb, lab, m, wheels)
    ys, xs = np.where(m)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    # soft alpha edge
    alpha = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 0.6) * 255
    alpha[m == 0] *= 0.6
    body = np.dstack([rgb, alpha.astype(np.uint8)])
    # wheel crops, then dark wheel wells in the body underneath them
    yy, xx = np.mgrid[0:h, 0:w]
    r_out = max(c[2] for c in wheels) * 1.06
    d = int(np.ceil(r_out * 2)) + 2
    crops = []
    for cx, cy, r in wheels:
        rr = r * 1.06
        crop = np.zeros((d, d, 4), np.uint8)
        gy, gx = np.mgrid[0:d, 0:d]
        sx = np.clip((gx - d / 2 + cx).round().astype(int), 0, w - 1)
        sy = np.clip((gy - d / 2 + cy).round().astype(int), 0, h - 1)
        crop[..., :3] = rgb[sy, sx]
        dist = np.hypot(gx + 0.5 - d / 2, gy + 0.5 - d / 2)
        crop[..., 3] = (np.clip(rr - dist + 0.5, 0, 1) * 255).astype(np.uint8)
        crops.append(crop)
        well = (xx - cx) ** 2 + (yy - cy) ** 2 <= (r * 1.0) ** 2
        body[well, :3] = (18, 20, 22)
    # crop everything to the car's box
    body = body[y0:y1, x0:x1]
    paint = np.dstack([shade, shade, shade, palpha])[y0:y1, x0:x1]
    bw, bh = x1 - x0, y1 - y0
    H = max(bh, d)
    atlas = np.zeros((H, bw * 2 + d * 2, 4), np.uint8)
    atlas[:bh, :bw] = body; atlas[:bh, bw:bw * 2] = paint
    atlas[:d, bw * 2:bw * 2 + d] = crops[0]; atlas[:d, bw * 2 + d:] = crops[1]
    Image.fromarray(atlas, 'RGBA').save(os.path.join(out_dir, cid + '.webp'), 'WEBP', quality=92, alpha_quality=100, method=6)
    deck = rear_deck(m, wheels)
    rel = lambda x, y: [round(x - x0, 1), round(y - y0, 1)]
    return cid, {
        'w': bw, 'h': bh, 'wheelSize': d,
        'wheels': [rel(cx, cy) + [round(r, 1)] for cx, cy, r in wheels],
        'floor': round(max(c[1] + c[2] for c in wheels) - y0, 1),
        'deck': rel(*deck), 'belt': round(belt_y - y0, 1),
        'paint': paint_hex, 'paintL': round(paint_L, 1), 'lab': [round(float(v), 1) for v in lab_med], 'chroma': round(chroma, 1),
        'paintCover': round(float((paint[..., 3] > 127).sum()) / max(1, (body[..., 3] > 127).sum()), 3),
        'hough': bool(hough)
    }

def recolour(paint, Lm, rgb):
    """Python twin of the game's recolour: keep the panel's lightness offsets, swap in the new hue."""
    t = cv2.cvtColor(np.uint8([[rgb]]), cv2.COLOR_RGB2LAB)[0, 0].astype(np.float32)
    off = paint[..., 0] - 128
    lo, hi = min(3.0, t[0] / max(Lm, 1)), (255 - t[0]) / max(255 - Lm, 1)
    Lnew = t[0] + np.where(off < 0, off * lo, off * hi)
    sat = np.clip(1 - np.maximum(0, Lnew - 200) / 70, 0.15, 1)
    lab = np.dstack([Lnew, 128 + (t[1] - 128) * sat, 128 + (t[2] - 128) * sat]).clip(0, 255).astype(np.uint8)
    return np.dstack([cv2.cvtColor(lab, cv2.COLOR_LAB2RGB), paint[..., 3].astype(np.uint8)])

def qa_sheet(out_dir, manifest, path):
    """Contact sheet: each car's layers over a dark strip, wheels marked, paint recoloured red."""
    ids = sorted(manifest); cols = 5; cw, ch = 440, 380
    sheet = Image.new('RGB', (cw * cols, ch * ((len(ids) + cols - 1) // cols)), (40, 44, 48))
    for i, cid in enumerate(ids):
        mf = manifest[cid]; a = Image.open(os.path.join(out_dir, cid + '.webp')).convert('RGBA')
        bw, bh, d = mf['w'], mf['h'], mf['wheelSize']
        body = a.crop((0, 0, bw, bh)); paint = np.array(a.crop((bw, 0, bw * 2, bh))).astype(np.float32)
        tile = Image.new('RGBA', (cw, ch), (66, 61, 92, 255))
        tile.alpha_composite(body, (10, 10))
        wl = [a.crop((bw * 2, 0, bw * 2 + d, d)), a.crop((bw * 2 + d, 0, bw * 2 + 2 * d, d))]
        for (cx, cy, r), wimg in zip(mf['wheels'], wl):
            tile.alpha_composite(wimg.rotate(30), (int(10 + cx - d / 2), int(10 + cy - d / 2)))
        # recoloured version below
        rec = recolour(paint, mf['paintL'], (40, 110, 230))
        y2 = 10 + bh + 6
        tile.alpha_composite(body, (10, y2)); tile.alpha_composite(Image.fromarray(rec, 'RGBA'), (10, y2))
        for (cx, cy, r), wimg in zip(mf['wheels'], wl):
            tile.alpha_composite(wimg, (int(10 + cx - d / 2), int(y2 + cy - d / 2)))
        sheet.paste(tile.convert('RGB'), ((i % cols) * cw, (i // cols) * ch))
        from PIL import ImageDraw
        ImageDraw.Draw(sheet).text(((i % cols) * cw + 4, (i // cols) * ch + ch - 14), f"{cid} {'H' if mf['hough'] else 'GUESS'} cover {mf['paintCover']}", fill=(255, 255, 255))
    sheet.save(path)

if __name__ == '__main__':
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    mpath = os.path.join(out, 'manifest.json')
    only = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
    manifest = json.load(open(mpath)) if only and os.path.exists(mpath) else {}
    srcs = sorted(glob.glob(os.path.join(src, '*.png'))) or sorted(glob.glob(os.path.join(src, '*.webp')))
    for p in srcs:
        if only and os.path.splitext(os.path.basename(p))[0] not in only: continue
        cid, info = (process_keyed if p.endswith('.png') else process)(p, out); manifest[cid] = info
        if not info['hough']: print('wheel fallback:', cid)
    with open(os.path.join(out, 'manifest.json'), 'w') as f: json.dump(manifest, f, separators=(',', ':'))
    with open(os.path.join(out, 'manifest.js'), 'w') as f: f.write('window.KM_ART=' + json.dumps(manifest, separators=(',', ':')) + ';\n')
    if '--sheet' in sys.argv: qa_sheet(out, {k: manifest[k] for k in (only or manifest)}, sys.argv[sys.argv.index('--sheet') + 1])
    print(len(manifest), 'cars prepared')
