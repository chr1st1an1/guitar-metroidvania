/**
 * Groove — combo counter and the "Gain" (overdrive) meter.
 * Pure game logic, no Phaser dependency.
 */
import type { HitResult } from './RhythmEngine';

export interface GrooveTuning {
  max: number;
  perOnBeat: number;
  perComboStep: number;
  maxComboBonus: number;
  chargedBonus: number;
  decayPerSec: number;
}

export class Groove {
  combo = 0;
  bestCombo = 0;
  gain = 0;

  constructor(private readonly tuning: GrooveTuning) {}

  get gainRatio(): number {
    return this.gain / this.tuning.max;
  }

  get isGainFull(): boolean {
    return this.gain >= this.tuning.max;
  }

  /** Registers a judged action and returns the gain gained. */
  register(hit: HitResult, charged = false): number {
    if (hit.judgement !== 'ON_BEAT') {
      this.combo = 0;
      return 0;
    }
    this.combo++;
    this.bestCombo = Math.max(this.bestCombo, this.combo);
    const t = this.tuning;
    const bonus = Math.min(t.maxComboBonus, (this.combo - 1) * t.perComboStep);
    const amount = t.perOnBeat + bonus + (charged ? t.chargedBonus : 0);
    const before = this.gain;
    this.gain = Math.min(t.max, this.gain + amount);
    return this.gain - before;
  }

  update(dtSec: number): void {
    if (this.gain > 0 && !this.isGainFull) {
      this.gain = Math.max(0, this.gain - this.tuning.decayPerSec * dtSec);
    }
  }

  /** Getting hit: the combo breaks and some Gain leaks away. */
  penalize(gainLoss: number): void {
    this.combo = 0;
    this.gain = Math.max(0, this.gain - gainLoss);
  }

  /** Spends the whole meter (for Full Stack). Returns true if it was full. */
  spendAll(): boolean {
    if (!this.isGainFull) return false;
    this.gain = 0;
    return true;
  }
}
