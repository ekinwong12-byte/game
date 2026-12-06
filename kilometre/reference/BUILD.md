# Claude build brief • Kilometre

Build a side-view, single-player 1,000-metre drag racer for desktop and mobile browsers. Use this pack as the starting art and data. Ship a playable loop from garage to staging, race, timing slip, retune, and rematch. The signature matchup is a tuned Malaysian compact against a Japanese performance car on a fictional floodlit drag strip in Sepang. Use metric units and a finish beam exactly 1,000 m from the start.

## Start here

Open Garage.html directly to inspect all 95 cars and experiment with their appearance. The catalog keeps changes while the page stays open. cars.json is the canonical roster. Use its stable string IDs for garage saves and opponent builds. The hp and kg fields are illustrative game-balance inputs. Body codes are h hatchback, s sedan, c coupe, f fastback, m mid-engine sports car, r roadster, v tall utility vehicle, w wagon and u pickup. style is a deterministic illustration index.

Use renderer.js in a browser via a script tag, or require it in a CommonJS build. Call renderCar(car, options) to get a transparent SVG string. The files in assets/ are ready-to-use default sprites. The layered cars share nine stylized silhouette families. Preserve front/rear wheel anchors, glass, light clusters, door seams and rocker panels when refining individual models. For moving wheels, rotate each wheel’s inner artwork about its own translated origin. Give SVG definition IDs unique instance prefixes when two copies of the same car appear inline.

| Visual option | Values |
| --- | --- |
| paint, rimColor | Six-digit hex colors |
| rim | six-spoke, classic, split, mesh, disc |
| kit | stock, wide |
| wing, low, stripe | independent booleans |

## Race feel

Stage two cars side by side. Hold throttle to build launch RPM. Show three amber lights, then green. Releasing the hold launches the car and engages automatic full throttle for the run. An early release records a red light. Launching near the selected target RPM balances clutch bog against wheelspin. Press Space or tap Shift to upshift. Ignore key repeat. Show a large tachometer with a shift-light band, gear, km/h, distance and gap. Keep the player car on screen as the track and lane markers scroll. Let the opponent pull ahead or fall behind. Use the same simulation for both lanes and vary the AI’s reaction delay and shift error by difficulty.

Implement a fixed 1/120 s physics step with interpolated drawing. Start with a six-speed gearbox, 0.31 m tyre radius and 7,800 RPM limiter. Compute engine RPM from wheel speed times gear and final drive once the clutch engages. Blend clutch engagement during launch so the engine can deliver torque from rest. Use a normalized torque curve sampled across RPM, scaled so peak shaft power matches the build’s rated hp. Multiply torque by gear ratio, final drive and drivetrain efficiency, then divide by tyre radius. Limit drive force by driven-axle grip; subtract rolling resistance and aerodynamic drag proportional to speed squared. Integrate acceleration, velocity and distance in SI units. Interrupt power during shifts and apply the limiter when the driver holds a gear too long.

Interpolate line crossing between simulation ticks. Record reaction time separately. Elapsed time starts at vehicle launch. The winner is the first across the line after green, so reaction time affects the result. Display 60 ft (18.288 m), 400 m, 800 m, 1,000 m elapsed time and finish speed. Show both slips after both finish, with distinct outcomes for a foul or tie.

## Garage and tuning

Make every roster entry selectable in free play. Provide stock reset, a preview of installed changes and one saved build per car. Use these starting values for playtesting.

| Slot | Choices and gameplay effect |
| --- | --- |
| Intake + exhaust | Stock, street (+4% base torque), race (+8%) |
| Forced induction | Off or turbo kit. Boost slider 0.2–1.4 bar. Blend extra torque in above 3,200 RPM, reaching full boost by 4,500 RPM. Add 18 kg. |
| Tyres | Street, semi-slick or drag radial. Start grip coefficients at 0.95, 1.15 and 1.4. |
| Weight reduction | Stock, stage 1 (−5% body mass), stage 2 (−10%). Add installed hardware mass afterward. |
| Transmission | Street, sport or race. Start shift interruptions at 300, 210 and 120 ms. |
| Final drive | 3.00–5.00 in 0.05 steps. Show predicted redline speed per gear. |
| Gear ratios | Six adjustable ratios, descending from first to sixth. Reject overlapping ratios with an inline explanation. |
| Launch control | 2,000–6,500 RPM in 100 RPM steps. Carry this setting to the staging tachometer. |
| Appearance | Body paint, wheel finish and design, wide kit, wing, stance and stripe. Render the saved look in both garage and race. |

Start with three quick builds based on the supplied roster. Give a street Perodua Myvi SE semi-slicks and a short final drive, a Proton Satria GTi a turbo kit and drag radials, and a Nissan Skyline GT-R R34 sport transmission and tall gearing. Preserve the stock entry behind each preset. Display estimated power, mass and gear speeds before committing changes.

## Ship checks

- Select each of the 95 cars and complete a race with representatives of FWD, RWD and AWD. Check that a stock Kancil can finish as reliably as a GT-R.
- Compare identical launches at 30, 60 and 120 Hz display refresh. Timing slips should match to within one physics tick.
- Verify red-light launches, late shifts, wheelspin, limiter behavior and finish interpolation. A longer ratio must increase theoretical redline speed.
- Save two differently colored and tuned cars, reload the game and verify that each keeps its own setup. Resetting one car must preserve the other.
- Test touch controls in landscape and portrait, keyboard-only navigation, restart after finish, and pause/resume after switching tabs. Show shift timing using text or shape as well as color.

## Race HUD direction

Open Race-HUD.html for the interactive reference. Play or scrub the sample trace to inspect race order changes, gauge needles, the shift cue and the finish state. The trace illustrates presentation. In the game, bind each element to the fixed-step simulation and derive competitor standings from actual lane distances.

Retain the supplied reference image’s hierarchy. Place the distance rail and compact race order at the top, the side-view strip and finish gantry in the middle, then the instrument cluster below. Use an orange tachometer on the left, a large central gear readout with a consistently positioned shift cue, and a mint speedometer on the right. Pair each analog dial with a digital value. Keep boost, exhaust temperature, intake temperature and air/fuel ratio in a quieter row of four readouts. The original mile markers become 250 m increments. Use the prototype palette, spacing and dial shapes. Show the staging lights in the scene and replace the prototype playback controls with the state-appropriate launch, shift or rematch action. On touch screens, give that action a target at least 48 CSS pixels high.
