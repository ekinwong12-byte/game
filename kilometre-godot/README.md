# KILOMETRE — Godot 4 project

A GDScript port of the browser game. It is a 1,000 m side-view drag race with 95 cars, the tuning garage, per-car engine voices and a four-screen landscape HUD.

## Open it

1. Unzip, then in **Godot 4.7** (4.2 or newer works) choose **Import**, select this folder's `project.godot`, and **Import & Edit**.
2. The first open imports the 190 car textures, which takes a few seconds.
3. Press **F5** (Run Project).

The renderer is GL Compatibility, so the same project runs on desktop, Android and Web. The window is 1280×720 landscape, stretch mode `canvas_items` / `expand`, and the sensor-landscape orientation is set for phones.

## Controls

| Action | Keyboard | Touch / mouse |
| --- | --- | --- |
| Stage, build launch RPM | hold **Space** / **↑** / **W** | hold the big amber button |
| Launch | release on green | release on green |
| Shift up | press again | tap |
| Pause | **P** / **Esc** | PAUSE |
| Restart | **R** | RESTART |
| Photo finish | **Space** play/pause, **← / →** one tick | ▶, scrubber, 0.5×, RESULTS |

## What's inside

| Path | Port of | What it does |
| --- | --- | --- |
| `scripts/sim.gd` (`KMSim`) | `sim.js` | Fixed 1/120 s physics: torque curve scaled to rated hp, factory turbo and turbo kits, clutch slip, tyre grip and wheelspin, weight transfer, shift cut, rev limiter; tree, reaction time, red lights, AI driver, garage maths |
| `scripts/motor.gd` (`Motor`) | `audio/engine.js` | The supplied engine synth, sample for sample: firing pulses per engine family, exhaust/intake resonances, turbo spool, lift-off release, shift cut, tyre squeal. Extra realism layers on top: overrun crackle and shift bangs, turbo flutter and boost hiss, straight-cut gear whine, wind rush |
| `scripts/engine_voice.gd` | `audio.js` | Streams a Motor through an `AudioStreamGenerator` (22.05 kHz) into an "Engine" bus with a short outdoor reverb, compressor and limiter. The opponent is quieter, low-passed and panned |
| `scripts/paint.gd`, `scripts/car_sprite.gd` | `sprite.js` | Car atlases: Lab-space paint recolour that keeps reflections, stripe, five rim designs or a tinted stock rim, wide kit, wing, low stance, spinning wheels, launch squat |
| `scripts/dial.gd` | `analog()` in `app.js` | White-faced dials with redline arc, red needle and digital readout |
| `scripts/race_view.gd` | `app.js` / `index.html` | LAUNCH → LIVE RACE → PHOTO FINISH → RESULTS: standings, countdown, launch-control chip, gauges, SHIFT NOW, replay with the 1,000 m beam and crossing highlight, result cards |
| `scripts/garage_view.gd` | garage in `app.js` | All tuning and cosmetic options, ideal-run ET, shift-point table, engine audition, per-car saved builds |
| `scripts/data.gd` (autoload `KM`) | — | Roster, sprite manifest, builds and settings saved to `user://kilometre_save.json` |
| `data/cars.json` | `cars.js` + `audio/voices.js` | 95 cars with their voice parameters |
| `data/manifest.json`, `art/` | `art/` | The transparent sprites keyed from the green-screen pack: `art/<id>.webp` atlases `[body | paint shade | rear wheel | front wheel]`, and `art/full/<id>.webp` for the list and result cards |

## Status

This port was written without access to a Godot editor, so it has **not been run in Godot**. The physics, synth and colour code are line-for-line ports of JavaScript that is tested in the browser version. If the editor reports a script error on first open, it will point to the exact line; most fixes are a one-word change.

The engine synth runs in GDScript, about 44,000 samples a second for two cars. That is fine on desktop. On low-end phones, lower `RATE` in `scripts/engine_voice.gd` to 16000 if the audio crackles.
