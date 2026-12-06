/* Kilometre — engine voices. Wraps the supplied AudioWorklet ('drag-motor', audio/worklet.js).
   Each car's roster engineProfile selects its voice; live telemetry drives it every frame. */
(function () {
  'use strict';
  const A = {
    ctx: null, master: null, ready: null, failed: null,
    volume: 0.8, muted: false,
    // Must be called from a user gesture the first time (autoplay policy).
    ensure() {
      if (this.ready) { if (this.ctx && this.ctx.state === 'suspended' && !this.held) this.ctx.resume().catch(() => {}); return this.ready; }
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC || !window.AudioWorkletNode) { this.failed = 'Web Audio worklets are not supported in this browser.'; return (this.ready = Promise.resolve(false)); }
      if (location.protocol === 'file:') { this.failed = 'Engine audio needs the game served over http (see README).'; return (this.ready = Promise.resolve(false)); }
      try {
        this.ctx = new AC({ latencyHint: 'interactive' });
        const comp = this.ctx.createDynamicsCompressor(); comp.threshold.value = -10; comp.ratio.value = 4;
        this.master = this.ctx.createGain(); this.applyGain(true);
        this.master.connect(comp); comp.connect(this.ctx.destination);
        this.ready = this.ctx.audioWorklet.addModule('audio/worklet.js').then(() => true, e => { this.failed = 'Could not load the engine worklet: ' + e.message; return false; });
      } catch (e) { this.failed = e.message; this.ready = Promise.resolve(false); }
      return this.ready;
    },
    applyGain(now) {
      if (!this.master) return;
      const v = this.muted ? 0 : this.volume * this.volume; // perceptual taper
      if (now) this.master.gain.value = v; else this.master.gain.setTargetAtTime(v, this.ctx.currentTime, 0.03);
    },
    setVolume(v) { this.volume = Math.max(0, Math.min(1, v)); this.applyGain(); },
    setMuted(m) { this.muted = !!m; this.applyGain(); },
    // A voice: one worklet per car. level 1 = player; the opponent runs quieter and slightly duller (farther lane).
    voice(profile, level, far) {
      if (!this.ctx || this.failed) return null;
      try {
        const node = new AudioWorkletNode(this.ctx, 'drag-motor', { numberOfInputs: 0, numberOfOutputs: 1, outputChannelCount: [1], processorOptions: { profile } });
        const gain = this.ctx.createGain(); gain.gain.value = 0;
        let tail = gain;
        node.connect(gain);
        if (far) { const lp = this.ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 2600; gain.connect(lp); tail = lp; }
        let pan = null;
        if (this.ctx.createStereoPanner) { pan = this.ctx.createStereoPanner(); pan.pan.value = far ? 0.25 : -0.08; tail.connect(pan); tail = pan; }
        tail.connect(this.master);
        const ctx = this.ctx;
        const v = {
          profile, node, gain, level, last: null,
          set(t) { node.port.postMessage(t); this.last = t; },
          event(type, strength) { node.port.postMessage({ event: type, strength }); },
          fade(to, tc) { gain.gain.setTargetAtTime(to * level, ctx.currentTime, tc || 0.08); },
          stop() { try { gain.gain.setTargetAtTime(0, ctx.currentTime, 0.05); setTimeout(() => { try { node.disconnect(); gain.disconnect(); if (pan) pan.disconnect(); } catch (e) { /* gone */ } }, 300); } catch (e) { /* closed */ } }
        };
        v.fade(1, 0.15);
        return v;
      } catch (e) { this.failed = e.message; return null; }
    },
    held: false,
    suspend() { this.held = true; if (this.ctx && this.ctx.state === 'running') this.ctx.suspend().catch(() => {}); },
    resume() { this.held = false; if (this.ctx && this.ctx.state === 'suspended') this.ctx.resume().catch(() => {}); },
    close() { if (this.ctx) { try { this.ctx.close(); } catch (e) { /* ok */ } } this.ctx = null; this.ready = null; }
  };
  window.KMAudio = A;
})();
