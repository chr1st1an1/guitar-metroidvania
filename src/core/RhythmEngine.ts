/**
 * RhythmEngine — the game's musical clock and hit judge.
 *
 * Framework-agnostic: it never imports Phaser. Time comes from an injected clock
 * function returning seconds (in game this is the latency-compensated AudioContext time),
 * so the same timeline drives both the audio scheduler and the visuals.
 */

export type Judgement = 'ON_BEAT' | 'OFF_BEAT';

export interface HitResult {
  judgement: Judgement;
  /** Index of the beat closest to the hit. */
  beatIndex: number;
  /** Signed distance to that beat in ms (negative = early, positive = late). */
  offsetMs: number;
  /** Time (clock seconds) at which the hit was judged. */
  time: number;
}

export interface RhythmEngineOptions {
  bpm: number;
  hitWindowMs: number;
  beatsPerBar?: number;
}

export type Clock = () => number;

export class RhythmEngine {
  private _bpm: number;
  private _hitWindowMs: number;
  readonly beatsPerBar: number;
  private startTime = Number.POSITIVE_INFINITY;
  private running = false;
  /** Beats that already granted an ON-BEAT — prevents spamming one beat for multiple hits. */
  private consumedBeat = Number.NEGATIVE_INFINITY;
  private lastPolledBeat = Number.NEGATIVE_INFINITY;

  constructor(private readonly clock: Clock, opts: RhythmEngineOptions) {
    this._bpm = opts.bpm;
    this._hitWindowMs = opts.hitWindowMs;
    this.beatsPerBar = opts.beatsPerBar ?? 4;
  }

  get bpm(): number {
    return this._bpm;
  }

  /** Seconds per beat. */
  get beatDuration(): number {
    return 60 / this._bpm;
  }

  get hitWindowMs(): number {
    return this._hitWindowMs;
  }

  /** Hit window as a fraction of one beat (useful for drawing). */
  get hitWindowBeats(): number {
    return this._hitWindowMs / 1000 / this.beatDuration;
  }

  get isRunning(): boolean {
    return this.running;
  }

  now(): number {
    return this.clock();
  }

  /** Starts the beat grid so that beat 0 lands `delaySec` from now. */
  start(delaySec = 0): number {
    this.startTime = this.clock() + delaySec;
    this.running = true;
    this.consumedBeat = Number.NEGATIVE_INFINITY;
    this.lastPolledBeat = Math.floor(this.beatPosition());
    return this.startTime;
  }

  stop(): void {
    this.running = false;
  }

  /** Absolute clock time of beat `index`. */
  beatTime(index: number): number {
    return this.startTime + index * this.beatDuration;
  }

  /** Fractional beat count since beat 0 (negative during the lead-in). */
  beatPosition(time = this.clock()): number {
    if (!this.running) return Number.NEGATIVE_INFINITY;
    return (time - this.startTime) / this.beatDuration;
  }

  currentBeat(time = this.clock()): number {
    return Math.floor(this.beatPosition(time));
  }

  /** 0..1 progress through the current beat. */
  phase(time = this.clock()): number {
    const p = this.beatPosition(time);
    if (!Number.isFinite(p)) return 0;
    return p - Math.floor(p);
  }

  isDownbeat(beatIndex: number): boolean {
    return ((beatIndex % this.beatsPerBar) + this.beatsPerBar) % this.beatsPerBar === 0;
  }

  /** Closest beat to `time` and the signed distance to it in seconds. */
  nearestBeat(time = this.clock()): { index: number; offsetSec: number } {
    const index = Math.round(this.beatPosition(time));
    return { index, offsetSec: time - this.beatTime(index) };
  }

  /**
   * Judges an action performed at `time`. Each beat can only grant one ON-BEAT,
   * so mashing the button does not farm the window.
   */
  judge(time = this.clock()): HitResult {
    if (!this.running) {
      return { judgement: 'OFF_BEAT', beatIndex: 0, offsetMs: 0, time };
    }
    const { index, offsetSec } = this.nearestBeat(time);
    const offsetMs = offsetSec * 1000;
    let judgement: Judgement = 'OFF_BEAT';
    if (Math.abs(offsetMs) <= this._hitWindowMs && index !== this.consumedBeat && index >= 0) {
      judgement = 'ON_BEAT';
      this.consumedBeat = index;
    }
    return { judgement, beatIndex: index, offsetMs, time };
  }

  /**
   * Creates an independent poller for a subdivision of the beat (e.g. 2 = eighth notes).
   * Each call returns the step indices crossed since the previous call.
   */
  createStepPoller(stepsPerBeat: number): () => number[] {
    let last = Math.floor(this.beatPosition() * stepsPerBeat);
    return () => {
      if (!this.running) return [];
      const cur = Math.floor(this.beatPosition() * stepsPerBeat);
      const out: number[] = [];
      if (!Number.isFinite(last)) last = cur;
      if (cur > last) {
        for (let s = Math.max(last + 1, cur - 8); s <= cur; s++) if (s >= 0) out.push(s);
        last = cur;
      }
      return out;
    };
  }

  /** Returns the beats crossed since the previous poll (call once per frame). */
  pollBeats(time = this.clock()): number[] {
    if (!this.running) return [];
    const cur = this.currentBeat(time);
    const out: number[] = [];
    if (cur > this.lastPolledBeat) {
      // Cap to avoid huge bursts after a tab was in the background.
      const from = Math.max(this.lastPolledBeat + 1, cur - 8);
      for (let b = from; b <= cur; b++) if (b >= 0) out.push(b);
      this.lastPolledBeat = cur;
    }
    return out;
  }
}
