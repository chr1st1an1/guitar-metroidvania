/**
 * AttackGate — decides when the hero may attack again. Pure logic, no Phaser.
 *
 * Anti-mash rules:
 *  - ON-BEAT hit on beat n: the next attack unlocks when the hit window of beat n+1 opens,
 *    i.e. at most one attack per beat, without ever eating into the next beat's window.
 *  - OFF-BEAT hit: the guitar "jams" for `jamSec` (a miss is a real cost, not a free retry).
 *  - Pressing again during the post-hit cooldown counts as a miss and jams the guitar too —
 *    otherwise mashing would land on every beat window the moment the cooldown ends.
 *  - Presses during a jam are ignored (they neither attack nor extend the jam).
 * One attack per key press (no auto-fire while held) is enforced by the caller via key-down edges.
 * A fully charged Distortion attack is not gated: the caller fires it on release even while locked
 * (and registers it, so an off-beat release still jams); a short tap while locked stays penalised.
 */
import type { HitResult, RhythmEngine } from './RhythmEngine';

export type LockReason = 'none' | 'cooldown' | 'jam';

export interface AttackGateTuning {
  /** Lock after an OFF-BEAT attack, in seconds. */
  jamSec: number;
}

type BeatGrid = Pick<RhythmEngine, 'beatTime' | 'hitWindowMs'>;

export class AttackGate {
  private lockedUntil = Number.NEGATIVE_INFINITY;
  private lockStart = Number.NEGATIVE_INFINITY;
  private reason: LockReason = 'none';

  constructor(
    private readonly grid: BeatGrid,
    private readonly tuning: AttackGateTuning,
  ) {}

  canAttack(time: number): boolean {
    return time >= this.lockedUntil;
  }

  lockReason(time: number): LockReason {
    return this.canAttack(time) ? 'none' : this.reason;
  }

  /** 1 right after locking → 0 when unlocked (for UI). */
  lockProgress(time: number): number {
    if (this.canAttack(time)) return 0;
    const span = this.lockedUntil - this.lockStart;
    return span > 0 ? (this.lockedUntil - time) / span : 0;
  }

  /** Records an attack that was allowed and judged, and locks accordingly. */
  register(hit: HitResult): void {
    this.lockStart = hit.time;
    if (hit.judgement === 'ON_BEAT') {
      this.reason = 'cooldown';
      this.lockedUntil = this.grid.beatTime(hit.beatIndex + 1) - this.grid.hitWindowMs / 1000;
    } else {
      this.reason = 'jam';
      this.lockedUntil = hit.time + this.tuning.jamSec;
    }
  }

  /**
   * A press that arrived while locked. During the cooldown it counts as a miss ("too fast")
   * and jams; during a jam it is ignored.
   */
  pressWhileLocked(time: number): 'jam' | 'ignored' {
    if (this.lockReason(time) !== 'cooldown') return 'ignored';
    this.lockStart = time;
    this.reason = 'jam';
    this.lockedUntil = time + this.tuning.jamSec;
    return 'jam';
  }

  reset(): void {
    this.lockedUntil = Number.NEGATIVE_INFINITY;
    this.reason = 'none';
  }
}
