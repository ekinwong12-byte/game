# KILOMETRE — 1,000 m drag racing

A side-view, 2D drag racer for the browser: a 1,000 m standing start on a floodlit strip in Sepang. It has 95 Malaysian and JDM cars, a deep tuning garage, and a distinct engine voice for every car. It plays best in **landscape**, on a phone or a desktop.

## Launch

The game is static files with no build step, but it must be **served over http**. The engine voices use an AudioWorklet, and paint recolouring reads canvas pixels; browsers allow neither from `file://`.

```
cd kilometre
python3 -m http.server 8000
# open http://localhost:8000/
```

To play on a phone, serve the folder on your LAN (`python3 -m http.server 8000 --bind 0.0.0.0`) and open `http://<computer-ip>:8000/`. Browsers only allow AudioWorklets on localhost or HTTPS, so for engine sound on a phone, serve over HTTPS or use a tunnel. In ⚙ settings, **Fullscreen landscape** locks the orientation where the browser supports it. On portrait phones the game shows a prompt to rotate.

## Play

| Action | Keyboard | Touch |
| --- | --- | --- |
| Stage, then build launch RPM | hold **Space** (or **↑** / **W**) | hold the big amber button |
| Launch | release on green | release on green |
| Shift up | press **Space** again | tap the button |
| Pause / resume | **P** or **Esc** | Pause |
| Restart | **R** | Restart |
| Photo finish | **Space** play/pause, **←/→** step one tick | ▶ / scrubber / 0.5× / Results |

The race runs across four screens:

1. **Launch.** A standings board shows position, car, build, km/h and grid status. A 3 · 2 · 1 · GO countdown sits over the track (the three ambers, then green). The launch-control chip shows your target RPM and the exact control to use: *Hold to stage*, *Release on green*, then *Release to launch*.
2. **Live race.** The same layout, with the gap in metres instead of grid status. White-faced RPM (left) and km/h (right) dials, sized to the car's real rev limit and gearing. A boost gauge sits above a large gear number, with **SHIFT NOW** at the shift point. EGT, air/fuel and intake temperature run along the lower row.
3. **Photo finish.** A replay of the recorded physics ticks, drawn through the same scene. An amber beam marks exactly 1,000 m, and the crossing frame is highlighted. Controls: play/pause, a scrubber with a marker at each crossing, jump-to-crossing buttons, 0.5×/1× speed and **Results**.
4. **Results.** One card per racer in finishing order: position, car, build, 400 m split, 1,000 m ET, trap speed, reaction time, 60 ft, 800 m, and the winning margin. **Rematch** and **Garage** are within thumb reach.

Every cue pairs its colour with text and a glyph shape. On narrow phones the build column collapses first, so RPM, speed, gear and the action button stay large.

## Garage

Every one of the 95 cars in `roster.json` has its own saved build, stored in `localStorage` under its roster ID.

- **Functional:** intake and exhaust (each +2% / +4%), a turbo kit on NA cars (+18 kg) or more boost on factory-turbo cars, tyres (street, semi-slick, drag radial), weight reduction, transmission (300, 210 or 120 ms shifts), final drive, all six ratios, and launch RPM. A shorter final drive changes acceleration *and* the shift speeds shown in the gear table. More boost on street tyres makes wheelspin easier.
- **Cosmetic:** factory paint or any colour (recoloured from the car's own shading, so reflections survive), rim design (stock or five styles), wheel finish, wide kit, rear wing, low stance, and a side stripe with its own colour.
- The garage preview, the list, the race and the result cards all draw the same layered composite.
- **▶ Rev engine** auditions the selected car's own voice.

## Engine audio

`audio/` is the supplied voice pack: `worklet.js`, `engine.js` and `voices.js`, with 95 voices keyed by `engineProfile`. Each car gets its own `drag-motor` worklet. Every frame it receives RPM, throttle, boost (bar), speed and tyre slip, plus events for the tree ambers and green, launch and each shift. A shift cuts the throttle, so revs fall audibly. Lifting under boost plays the turbo release. Stock NA cars send zero boost, so they have no turbo sound until a turbo kit is installed. The opponent gets its own quieter, slightly duller voice in the far lane. Volume and mute are in ⚙ settings and are saved.

## Car artwork

`assets/green/<id>.png` are the 95 source renders on a #00FF00 screen. They're kept as source assets. `tools/prepare_art.py` turns them into ready-to-load sprites once, at asset-prep time:

- The exact #00FF00 key is removed everywhere: the background, behind spoilers and between spokes. A narrow green-excess tolerance is used only on the 2 px fringe that touches the key, which is then despilled.
- Tinted glass that shows the green through it is un-mixed into semi-transparent neutral glass. Green paint (lime, British racing green) is far less green-dominant, so it stays solid.
- Inside each wheel disc there is no paint, so shadowed green between spokes is also keyed there.
- Wheels are found with a Hough transform and seated on the lowest opaque rows, so the tyres sit on the track surface.

```
python3 tools/prepare_art.py assets/green art        # ~3 min, needs numpy, pillow, opencv-python-headless
```

The script writes:

- `art/<id>.webp`, an atlas: `[ body | paint shade + mask | rear wheel | front wheel ]`.
- `art/full/<id>.webp`, the whole transparent sprite (used in the garage list).
- `art/manifest.json` and `art/manifest.js`: the box, wheel centres and radii, tyre floor, rear-deck point for the wing, belt line, and factory paint.

`sprite.js` composes a customised car from those layers. All 95 roster IDs resolve to 95 distinct sprites.

## Files

| File | Purpose |
| --- | --- |
| `index.html`, `style.css` | The HUD (launch / live race / photo finish / results), garage and settings |
| `app.js` | Scene, HUD binding, input, pause, replay, results, garage, persistence |
| `sim.js` | Fixed 1/120 s physics, race rules, AI driver, garage maths (UMD: browser + Node) |
| `sprite.js` | Layered car sprites: paint recolour, rims, kit, wing, SVG mounting |
| `audio.js` | Web Audio wrapper around the supplied engine worklet |
| `roster.json`, `cars.js` | The roster, and the same data as a script (generated by `tools/build_data.py`) |
| `tests/` | `sim.test.js` (Node), `ui.js` and `e2e.js` (Playwright, served over a local http server) |

## Tests

```
node tests/sim.test.js   # 15 physics/rules checks across all 95 cars
node tests/ui.js         # builds for 4 named cars survive reload, each races to results, voices are distinct, touch in portrait + landscape
node tests/e2e.js        # one full keyboard race; screenshots in tests/out/
```
