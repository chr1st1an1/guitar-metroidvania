/**
 * Armored Metronome Knight — pure enemy logic (no Phaser).
 *
 * The knight only ever acts on a kick-drum hit: the scene calls `onKick()` exactly
 * when a kick sounds, and the knight steps, turns, winds up or strikes. Between kicks
 * it is frozen in place. Its shield blocks everything except an ON-BEAT charged
 * Distortion attack; after that it can be damaged normally.
 */

export type KnightAction = 'none' | 'step' | 'turn' | 'windup' | 'strike' | 'stagger';
export type KnightHitResult = 'blocked' | 'shieldBroken' | 'damaged' | 'killed' | 'ignored';

export interface KnightOptions {
  x: number;
  minX: number;
  maxX: number;
  hp: number;
  stepPx: number;
  /** Step length while closing in on a player it has noticed (faster than patrolling). */
  chaseStepPx: number;
  /** Distance at which the knight notices the player and turns to face them. */
  aggroRange: number;
  /** Distance at which it winds up a strike. */
  strikeRange: number;
  /** Kicks the knight stays stunned after losing its shield. */
  staggerKicks: number;
  /**
   * Strikes delivered per wind-up. With 2, a wind-up is followed by a double slash on the next
   * two kicks (the second one only if the player is still in range) — a faster attack rhythm
   * that is still always telegraphed by the wind-up.
   */
  strikesPerWindup: number;
}

export interface KnightHit {
  damage: number;
  /** True only for an ON-BEAT charged Distortion attack. */
  breaksShield: boolean;
}

export class MetronomeKnight {
  x: number;
  dir: 1 | -1 = -1;
  hp: number;
  shield = true;
  alive = true;
  private windingUp = false;
  /** Follow-up strikes still owed by the current wind-up. */
  private followUps = 0;
  private stagger = 0;

  constructor(private readonly o: KnightOptions) {
    this.x = o.x;
    this.hp = o.hp;
  }

  get isWindingUp(): boolean {
    return this.windingUp;
  }

  get isStaggered(): boolean {
    return this.stagger > 0;
  }

  /**
   * Advances the knight by one kick.
   * @param playerX player's x position
   * @param playerOnLevel whether the player is roughly on the knight's floor level
   */
  onKick(playerX: number, playerOnLevel: boolean): KnightAction {
    if (!this.alive) return 'none';
    if (this.stagger > 0) {
      this.stagger--;
      this.windingUp = false;
      this.followUps = 0;
      return 'stagger';
    }
    if (this.windingUp) {
      this.windingUp = false;
      this.followUps = this.o.strikesPerWindup - 1;
      return 'strike';
    }

    const dx = playerX - this.x;
    const dist = Math.abs(dx);
    const facingPlayer = Math.sign(dx) === this.dir;
    const inStrikeRange = playerOnLevel && facingPlayer && dist <= this.o.strikeRange;

    if (this.followUps > 0) {
      this.followUps--;
      if (inStrikeRange) return 'strike';
      this.followUps = 0;
    }

    if (playerOnLevel && dist <= this.o.aggroRange && !facingPlayer && dist > 2) {
      this.dir = this.dir === 1 ? -1 : 1;
      return 'turn';
    }
    if (inStrikeRange) {
      this.windingUp = true;
      return 'windup';
    }

    const chasing = playerOnLevel && facingPlayer && dist <= this.o.aggroRange;
    // Don't walk into the player — hold position and let them come into range.
    const step = chasing ? Math.min(this.o.chaseStepPx, Math.max(0, dist - this.o.strikeRange * 0.6)) : this.o.stepPx;
    const nx = this.x + this.dir * step;
    if (nx < this.o.minX || nx > this.o.maxX) {
      if (chasing) return 'none'; // edge of its floor: wait there, facing the player
      this.dir = this.dir === 1 ? -1 : 1;
      return 'turn';
    }
    if (step < 1) return 'none';
    this.x = nx;
    return 'step';
  }

  takeHit(hit: KnightHit): KnightHitResult {
    if (!this.alive) return 'ignored';
    if (this.shield) {
      if (!hit.breaksShield) return 'blocked';
      this.shield = false;
      this.windingUp = false;
      this.followUps = 0;
      this.stagger = this.o.staggerKicks;
      return 'shieldBroken';
    }
    this.hp = Math.max(0, this.hp - hit.damage);
    if (this.hp === 0) {
      this.alive = false;
      return 'killed';
    }
    return 'damaged';
  }
}
