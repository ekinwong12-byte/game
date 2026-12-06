# Kilometre • realistic car art and audio

Claude, use this pack to build the requested 1,000 m drag racer. Every entry in roster.json maps an existing game ID to an individual realistic garage illustration and a dedicated model-specific engine voice. Use Race-HUD.html for the tachometer, speed, gear, shift cue and standings layout. BUILD.md describes the race and tuning. The artwork direction in this pack supersedes the original SVG styling.

Use cars/*.webp directly as garage cards. They are flat studio illustrations with backgrounds and labels. For live customization, prepare transparent body cutouts, wheel layers, paint masks and accessory layers. Treat badges, trim and generation details as concept art requiring model-reference checks before final production. Performance values are game-balance inputs.

Open Listen.html directly to audition any of the 95 cars. audio/voices.js stores each car’s synthesized timbre, simulated rev ceiling and stock boost target. These parameters are creative approximations. Drive boostBar from actual boost telemetry, using zero for an unboosted engine. A fitted turbo kit can override the stock target.

## Connect live audio

Serve the files over HTTPS or localhost. Once the user taps a sound or race control, create the audio context and resume it. Choose the active car's engineProfile when creating a voice. For each simulation update, post telemetry in the units shown below. Trigger shift once per accepted shift and launch once at clutch engagement. The voice automatically plays pressure release on a sharp boosted throttle lift. Close the context or disconnect and release the node when leaving the game, and suspend audio while paused.

```js
const context = new AudioContext();
await context.resume();
await context.audioWorklet.addModule('./audio/worklet.js');
const voice = new AudioWorkletNode(context, 'drag-motor', {
  numberOfInputs: 0, numberOfOutputs: 1, outputChannelCount: [1],
  processorOptions: { profile: car.engineProfile }
});
const volume = context.createGain();
volume.gain.value = 0.45;
voice.connect(volume).connect(context.destination);
voice.port.postMessage({ rpm: 5600, throttle: 0.95, boostBar: currentBoostBar, speedKmh: 132, slip: 0 });
voice.port.postMessage({ event: 'shift' });
```

throttle and slip use a 0–1 range. Supported discrete events are amber, green, launch, shift and lift. For an opponent, create a second quieter voice and drive it with that car's telemetry.
