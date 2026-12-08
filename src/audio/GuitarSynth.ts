/**
 * GuitarSynth — all game audio generated with the Web Audio API (no sample files).
 *
 *  - Drum machine (kick / snare / hi-hat / crash) scheduled with a lookahead scheduler
 *    on the RhythmEngine's beat grid.
 *  - Guitar: Karplus-Strong plucked strings rendered into AudioBuffers. Clean tone for
 *    off-beat riffs, power chords through a WaveShaper + cab-sim for on-beat hits.
 *
 * Timeline note: the RhythmEngine clock is `ctx.currentTime - outputLatency`. A sound
 * scheduled at audio time T is heard when the engine clock reads T, so beat times from
 * the engine can be used directly as audio start times.
 */
import { DRUM_PATTERN, STEPS_PER_BEAT } from '../core/DrumPattern';
import type { RhythmEngine } from '../core/RhythmEngine';

/** E-minor pentatonic around the low register (Hz) — used for riff notes. */
const RIFF_NOTES = [82.41, 98.0, 110.0, 123.47, 146.83, 164.81];


export class GuitarSynth {
  readonly ctx: AudioContext;
  private master: GainNode;
  private drumBus: GainNode;
  private guitarBus: GainNode;
  private sfxBus: GainNode;
  private noise: AudioBuffer;
  private distCurve: Float32Array<ArrayBuffer>;
  private pluckCache = new Map<string, AudioBuffer>();
  private latencySec = 0;
  private userOffsetSec = 0;

  private schedulerId: number | undefined;
  private nextStep = 0;
  private engine: RhythmEngine | null = null;

  // Clock smoothing: currentTime advances in render-quantum chunks; interpolate with performance.now().
  private lastCtxTime = -1;
  private lastPerf = 0;

  constructor() {
    const Ctor: typeof AudioContext =
      window.AudioContext ?? (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    this.ctx = new Ctor({ latencyHint: 'interactive' });

    const comp = this.ctx.createDynamicsCompressor();
    comp.threshold.value = -14;
    comp.ratio.value = 4;
    comp.attack.value = 0.003;
    comp.release.value = 0.15;
    this.master = this.ctx.createGain();
    this.master.gain.value = 0.8;
    this.master.connect(comp).connect(this.ctx.destination);

    this.drumBus = this.bus(0.7);
    this.guitarBus = this.bus(0.55);
    this.sfxBus = this.bus(0.6);

    this.noise = this.makeNoise(1.5);
    this.distCurve = this.makeDistortionCurve(60);
    this.measureLatency();
  }

  private bus(gain: number): GainNode {
    const g = this.ctx.createGain();
    g.gain.value = gain;
    g.connect(this.master);
    return g;
  }

  async resume(): Promise<void> {
    if (this.ctx.state !== 'running') await this.ctx.resume();
    this.measureLatency();
  }

  setUserOffsetMs(ms: number): void {
    this.userOffsetSec = ms / 1000;
  }

  private measureLatency(): void {
    const c = this.ctx as AudioContext & { outputLatency?: number };
    this.latencySec = (c.outputLatency || 0) + (c.baseLatency || 0);
  }

  /** Smoothed AudioContext time in seconds. */
  audioNow(): number {
    const t = this.ctx.currentTime;
    const p = performance.now();
    if (t !== this.lastCtxTime) {
      this.lastCtxTime = t;
      this.lastPerf = p;
      return t;
    }
    // Extrapolate inside a render quantum, but never by more than 40 ms.
    return t + Math.min(0.04, (p - this.lastPerf) / 1000);
  }

  /** Clock for the RhythmEngine: what the player is *hearing* right now. */
  readonly clock = (): number => this.audioNow() - this.latencySec - this.userOffsetSec;

  /** Converts a DOM event timestamp (performance.now() base) into engine clock time. */
  eventTimeToClock(eventTimeStamp: number): number {
    const ageSec = Math.max(0, (performance.now() - eventTimeStamp) / 1000);
    return this.clock() - Math.min(ageSec, 0.1);
  }

  // ---------------------------------------------------------------- drums

  startDrums(engine: RhythmEngine): void {
    this.stopDrums();
    this.engine = engine;
    this.nextStep = 0;
    const tick = () => this.scheduleAhead();
    tick();
    this.schedulerId = window.setInterval(tick, 25);
  }

  stopDrums(): void {
    if (this.schedulerId !== undefined) window.clearInterval(this.schedulerId);
    this.schedulerId = undefined;
    this.engine = null;
  }

  private scheduleAhead(): void {
    const engine = this.engine;
    if (!engine) return;
    const lookahead = 0.12;
    const horizon = this.ctx.currentTime + lookahead;
    const stepDur = engine.beatDuration / STEPS_PER_BEAT;
    for (;;) {
      const t = engine.beatTime(0) + this.nextStep * stepDur;
      if (t > horizon) break;
      if (t >= this.ctx.currentTime - 0.01) this.playStep(this.nextStep, Math.max(t, this.ctx.currentTime));
      this.nextStep++;
    }
  }

  private playStep(step: number, t: number): void {
    const s = DRUM_PATTERN[step % DRUM_PATTERN.length];
    const bar = Math.floor(step / DRUM_PATTERN.length);
    if (step % DRUM_PATTERN.length === 0 && bar % 4 === 0) this.crash(t);
    else if (s.hat) this.hat(t, s.hat);
    if (s.kick) this.kick(t);
    if (s.snare) this.snare(t);
  }

  kick(t: number): void {
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = 'sine';
    o.frequency.setValueAtTime(160, t);
    o.frequency.exponentialRampToValueAtTime(42, t + 0.12);
    g.gain.setValueAtTime(1.0, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.32);
    o.connect(g).connect(this.drumBus);
    o.start(t);
    o.stop(t + 0.35);
    // Beater click
    this.noiseHit(t, 0.012, 0.35, 'highpass', 2500, this.drumBus);
  }

  snare(t: number): void {
    this.noiseHit(t, 0.2, 0.7, 'highpass', 1200, this.drumBus);
    this.noiseHit(t, 0.12, 0.4, 'bandpass', 3500, this.drumBus);
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = 'triangle';
    o.frequency.setValueAtTime(220, t);
    o.frequency.exponentialRampToValueAtTime(160, t + 0.08);
    g.gain.setValueAtTime(0.55, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.12);
    o.connect(g).connect(this.drumBus);
    o.start(t);
    o.stop(t + 0.14);
  }

  hat(t: number, vel: number): void {
    this.noiseHit(t, 0.045, 0.22 * vel, 'highpass', 7500, this.drumBus);
  }

  crash(t: number): void {
    this.noiseHit(t, 1.2, 0.35, 'highpass', 5000, this.drumBus);
  }

  private noiseHit(
    t: number,
    dur: number,
    vol: number,
    type: BiquadFilterType,
    freq: number,
    out: AudioNode,
  ): void {
    const src = this.ctx.createBufferSource();
    src.buffer = this.noise;
    const f = this.ctx.createBiquadFilter();
    f.type = type;
    f.frequency.value = freq;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    src.connect(f).connect(g).connect(out);
    src.start(t, Math.random() * 0.5);
    src.stop(t + dur + 0.02);
  }

  // ---------------------------------------------------------------- guitar

  /** Picks a riff note: walks the pentatonic scale with the combo count. */
  noteFor(step: number): number {
    return RIFF_NOTES[((step % RIFF_NOTES.length) + RIFF_NOTES.length) % RIFF_NOTES.length];
  }

  /** Off-beat: clean, thin single note. */
  playClean(freq: number): void {
    const t = this.ctx.currentTime;
    const src = this.ctx.createBufferSource();
    src.buffer = this.pluck(freq * 2, 0.6, 0.996);
    const lp = this.ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 3200;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.7, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.55);
    src.connect(lp).connect(g).connect(this.guitarBus);
    src.start(t);
  }

  /** On-beat: distorted power chord (root + fifth + octave). */
  playDistorted(freq: number, heavy = false): void {
    const t = this.ctx.currentTime;
    const dur = heavy ? 1.4 : 0.6;
    const voices = heavy ? [freq / 2, freq, freq * 1.5, freq * 2] : [freq, freq * 1.5, freq * 2];
    const pre = this.ctx.createGain();
    pre.gain.value = heavy ? 3.2 : 2.4;
    for (const v of voices) {
      const s = this.ctx.createBufferSource();
      s.buffer = this.pluck(v, dur, 0.998);
      s.detune.value = (Math.random() - 0.5) * 12;
      if (heavy) s.detune.setTargetAtTime(-200, t + dur * 0.6, 0.25); // dive-bomb tail
      s.connect(pre);
      s.start(t);
    }
    const shaper = this.ctx.createWaveShaper();
    shaper.curve = this.distCurve;
    shaper.oversample = '4x';
    const hp = this.ctx.createBiquadFilter();
    hp.type = 'highpass';
    hp.frequency.value = 90;
    const mid = this.ctx.createBiquadFilter();
    mid.type = 'peaking';
    mid.frequency.value = 750;
    mid.gain.value = -6; // scooped mids
    mid.Q.value = 0.9;
    const cab = this.ctx.createBiquadFilter();
    cab.type = 'lowpass';
    cab.frequency.value = heavy ? 4200 : 3600;
    cab.Q.value = 0.8;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(heavy ? 0.42 : 0.32, t);
    g.gain.setTargetAtTime(0.0001, t + dur * 0.7, dur * 0.2);
    pre.connect(shaper).connect(hp).connect(mid).connect(cab).connect(g).connect(this.guitarBus);
  }

  /**
   * Missed the beat: a palm-muted, out-of-tune "chk" — two notes a semitone apart,
   * choked almost instantly, plus pick noise.
   */
  playMuted(freq: number): void {
    const t = this.ctx.currentTime;
    const lp = this.ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 700;
    lp.Q.value = 3;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.9, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.12);
    lp.connect(g).connect(this.guitarBus);
    for (const f of [freq * 2, freq * 2 * 1.0595]) {
      const src = this.ctx.createBufferSource();
      src.buffer = this.pluck(f, 0.2, 0.9);
      src.connect(lp);
      src.start(t);
    }
    this.noiseHit(t, 0.04, 0.25, 'bandpass', 2200, this.guitarBus);
  }

  /** Press while the guitar is still jammed / cooling down: a dry dead click. */
  playDeadClick(): void {
    this.noiseHit(this.ctx.currentTime, 0.025, 0.12, 'bandpass', 1500, this.sfxBus);
  }

  /** Charged attack released off-beat: a choked, fizzling chord. */
  playFizzle(freq: number): void {
    const t = this.ctx.currentTime;
    const s = this.ctx.createBufferSource();
    s.buffer = this.pluck(freq, 0.3, 0.99);
    const shaper = this.ctx.createWaveShaper();
    shaper.curve = this.distCurve;
    const bp = this.ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.value = 1400;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.18, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.25);
    s.connect(shaper).connect(bp).connect(g).connect(this.guitarBus);
    s.start(t);
  }

  /**
   * Karplus-Strong plucked string rendered offline into a cached AudioBuffer.
   * Cheap (a few ms) and sounds far more guitar-like than raw oscillators.
   */
  private pluck(freq: number, dur: number, decay: number): AudioBuffer {
    const key = `${freq.toFixed(2)}|${dur}|${decay}`;
    const cached = this.pluckCache.get(key);
    if (cached) return cached;
    const sr = this.ctx.sampleRate;
    const len = Math.floor(sr * dur);
    const buf = this.ctx.createBuffer(1, len, sr);
    const out = buf.getChannelData(0);
    const period = Math.max(2, Math.round(sr / freq));
    const ring = new Float32Array(period);
    for (let i = 0; i < period; i++) ring[i] = Math.random() * 2 - 1;
    let idx = 0;
    let prev = 0;
    for (let i = 0; i < len; i++) {
      const cur = ring[idx];
      const next = decay * 0.5 * (cur + prev);
      prev = cur;
      ring[idx] = next;
      out[i] = cur;
      idx = (idx + 1) % period;
    }
    this.pluckCache.set(key, buf);
    return buf;
  }

  // ---------------------------------------------------------------- sfx

  /** Pedal pickup: rising distorted arpeggio. */
  playPickup(): void {
    const notes = [82.41, 123.47, 164.81, 246.94];
    notes.forEach((n, i) => window.setTimeout(() => this.playDistorted(n, i === notes.length - 1), i * 110));
  }

  /** Cracked wall smashed: low boom + rubble noise. */
  playShatter(): void {
    const t = this.ctx.currentTime;
    this.noiseHit(t, 0.9, 0.9, 'lowpass', 900, this.sfxBus);
    this.noiseHit(t + 0.05, 0.5, 0.5, 'bandpass', 2200, this.sfxBus);
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = 'sine';
    o.frequency.setValueAtTime(90, t);
    o.frequency.exponentialRampToValueAtTime(28, t + 0.6);
    g.gain.setValueAtTime(1, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.7);
    o.connect(g).connect(this.sfxBus);
    o.start(t);
    o.stop(t + 0.75);
  }

  /** Wave bounced off something it cannot break. */
  playClink(): void {
    const t = this.ctx.currentTime;
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = 'square';
    o.frequency.setValueAtTime(1800, t);
    o.frequency.exponentialRampToValueAtTime(900, t + 0.06);
    g.gain.setValueAtTime(0.12, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.09);
    o.connect(g).connect(this.sfxBus);
    o.start(t);
    o.stop(t + 0.1);
  }

  /** Riff bouncing off armour: inharmonic metallic clang. */
  playClank(): void {
    const t = this.ctx.currentTime;
    for (const [f, v] of [[523, 0.14], [841, 0.1], [1307, 0.07]] as const) {
      const o = this.ctx.createOscillator();
      const g = this.ctx.createGain();
      o.type = 'square';
      o.frequency.value = f;
      g.gain.setValueAtTime(v, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.18);
      o.connect(g).connect(this.sfxBus);
      o.start(t);
      o.stop(t + 0.2);
    }
    this.noiseHit(t, 0.05, 0.3, 'highpass', 4000, this.sfxBus);
  }

  /** Player got hit: a bent, choked string + thump. */
  playHurt(): void {
    const t = this.ctx.currentTime;
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = 'sawtooth';
    o.frequency.setValueAtTime(330, t);
    o.frequency.exponentialRampToValueAtTime(80, t + 0.25);
    g.gain.setValueAtTime(0.25, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.28);
    o.connect(g).connect(this.sfxBus);
    o.start(t);
    o.stop(t + 0.3);
    this.noiseHit(t, 0.12, 0.5, 'lowpass', 700, this.sfxBus);
  }

  playThud(): void {
    this.noiseHit(this.ctx.currentTime, 0.08, 0.35, 'lowpass', 500, this.sfxBus);
  }

  private makeNoise(sec: number): AudioBuffer {
    const len = Math.floor(this.ctx.sampleRate * sec);
    const buf = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
    return buf;
  }

  private makeDistortionCurve(amount: number): Float32Array<ArrayBuffer> {
    const n = 2048;
    const curve = new Float32Array(new ArrayBuffer(n * 4));
    const k = amount;
    for (let i = 0; i < n; i++) {
      const x = (i * 2) / n - 1;
      curve[i] = ((1 + k) * x) / (1 + k * Math.abs(x));
    }
    return curve;
  }
}

let instance: GuitarSynth | null = null;

/** Lazily creates the shared synth. Must first be called from a user gesture. */
export function getSynth(): GuitarSynth {
  if (!instance) instance = new GuitarSynth();
  return instance;
}
