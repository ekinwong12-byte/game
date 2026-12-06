# Kilometre — 1,000 m drag racing

A side-view, single-player 1,000-metre drag racer for desktop and mobile browsers, built from the Kilometre pack (`reference/BUILD.md`). No build step and no dependencies: open `index.html` directly (it also works from `file://`) or serve the folder statically.

## Play

| Action | Keyboard | Touch |
| --- | --- | --- |
| Stage and build launch RPM | hold **Space** (or **↑** / **W**) | hold the big action button |
| Launch | release on green | release on green |
| Shift up | press **Space** again (key repeat is ignored) | tap the button |
| Pause / resume | **P** or **Esc** | Pause button |
| Restart | **R** | Restart button |

- If you let go before the first amber, the cars un-stage. Once the ambers are lit, letting go before green is a **red light**.
- After launch the throttle stays fully open. Shift when the LEDs fill and the cue reads **SHIFT NOW**. If the cue reads **WHEELSPIN · WAIT TO HOOK**, hold the gear: shifting while the tyres are still spinning bogs the car.
- The tachometer shows your launch-control target before the start and the shift-light band during the run. Each cue has a different text label and glyph shape, so it doesn't rely on colour.
- The race pauses itself when you switch tabs, and a held throttle on the line is cancelled, so it never counts as a launch.

## Garage

Every one of the 95 cars in `cars.json` can be raced. Each car keeps one saved build, stored in `localStorage` under its roster ID. Before you save, the garage previews the change against the stock and installed builds: estimated power, torque, mass, simulated 60 ft, 400 m and 1,000 m times, finish speed, wheelspin, and the speed at the limiter in each gear. Gear ratios that overlap are rejected, with an explanation next to the gear table. **Reset to stock** loads the stock setup into the preview and changes only that car. The opponent races with its own saved build.

On first launch the three quick builds are pre-installed: a street Myvi SE (semi-slicks, shorter final drive), a Satria GTi (turbo kit, drag radials) and a Skyline GT-R R34 (sport transmission, taller gearing). The default matchup is the turbo Satria against the R34.

## Files

| File | Purpose |
| --- | --- |
| `index.html`, `style.css` | Layout and styling, following `reference/Race-HUD.html` (palette, dials, hierarchy) |
| `sim.js` | Fixed 1/120 s physics, race rules, AI driver, garage maths (UMD: browser + Node) |
| `app.js` | Scene, HUD binding, input, pause, timing slips, garage, persistence |
| `renderer.js` | The supplied renderer, unmodified. Wheels are wrapped at runtime so they spin, and SVG IDs get a prefix for each copy |
| `cars.json` / `cars.js` | The canonical roster, and the same data as a script so the game also runs from `file://` |
| `tests/` | `sim.test.js` (Node ship checks), `ui.js` and `e2e.js` (Playwright) |

## Physics summary

Six-speed gearbox, 0.31 m tyres and a 7,800 rpm limiter. A normalised torque curve is scaled so that peak shaft power matches the rated hp. Intake upgrades multiply torque, and the turbo blends in from 3,200 to 4,500 rpm. Wheel force is torque × gear × final drive × efficiency ÷ radius. It is limited by grip on the driven axle (with weight transfer), and drag and rolling resistance are subtracted. During launch the clutch blends in over 0.3 s: too few revs bog the engine, too many spin the tyres. Spinning tyres lose grip until they hook up again. Shifts cut power for 300, 210 or 120 ms, depending on the transmission. Crossings of 60 ft, 400 m, 800 m and 1,000 m are interpolated between ticks. Elapsed time starts at launch. The winner is the first car to the line after green, so reaction time counts. A red light, a dead heat and a double foul each give a different result. Drawing interpolates between physics ticks, and input is timestamped and applied on the tick it falls in, so timing slips match across refresh rates.

## Tests

```
node tests/sim.test.js      # 15 ship checks (all 95 cars, refresh-rate parity, red light, limiter, wheelspin, ratios…)
node tests/ui.js            # needs Playwright + Chromium: persistence, touch portrait/landscape, pause, unique SVG IDs
node tests/e2e.js           # plays one full race with the keyboard and writes screenshots to tests/out/
```
