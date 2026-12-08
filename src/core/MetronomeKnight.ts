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
  /** Distance at which the knight notices the player and turns to face them. */
  aggroRange: number;
  /** Distance at which it winds up a strike. */
  strikeRange: number;
  /** Kicks the knight stays stunned after losing its shield. */
  staggerKicks: number;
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
      return 'stagger';
    }
    if (this.windingUp) {
      this.windingUp = false;
      return 'strike';
    }

    const dx = playerX - this.x;
    const dist = Math.abs(dx);
    const facingPlayer = Math.sign(dx) === this.dir;

    if (playerOnLevel && dist <= this.o.aggroRange && !facingPlayer && dist > 2) {
      this.dir = this.dir === 1 ? -1 : 1;
      return 'turn';
    }
    if (playerOnLevel && facingPlayer && dist <= this.o.strikeRange) {
      this.windingUp = true;
      return 'windup';
    }

    const nx = this.x + this.dir * this.o.stepPx;
    if (nx < this.o.minX || nx > this.o.maxX) {
      this.dir = this.dir === 1 ? -1 : 1;
      return 'turn';
    }
    // Don't walk into the player — hold position and let them come into range.
    if (playerOnLevel && facingPlayer && dist - this.o.stepPx < this.o.strikeRange * 0.6) return 'none';
    this.x = nx;
    return 'step';
  }

  takeHit(hit: KnightHit): KnightHitResult {
    if (!this.alive) return 'ignored';
    if (this.shield) {
      if (!hit.breaksShield) return 'blocked';
      this.shield = false;
      this.windingUp = false;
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
