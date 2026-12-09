/**
 * Snare Crawler — pure enemy logic (no Phaser).
 *
 * A small unarmored drum-shell crawler that only moves on the SNARE (beats 2 and 4), the
 * counterpart to the Metronome Knight, which moves on the kick. On each snare it hops one
 * step: patrolling its floor, or towards the player once it notices them. It has no shield,
 * so any riff hurts it — one ON-BEAT riff kills it.
 */

export type CrawlerAction = 'none' | 'hop' | 'turn';
export type CrawlerHitResult = 'damaged' | 'killed' | 'ignored';

export interface CrawlerOptions {
  x: number;
  minX: number;
  maxX: number;
  hp: number;
  /** Distance covered by one hop. */
  hopPx: number;
  /** Distance at which it starts hopping towards the player. */
  aggroRange: number;
}

export class SnareCrawler {
  x: number;
  dir: 1 | -1 = -1;
  hp: number;
  alive = true;

  constructor(private readonly o: CrawlerOptions) {
    this.x = o.x;
    this.hp = o.hp;
  }

  /**
   * Advances the crawler by one snare hit.
   * @param playerOnLevel whether the player is roughly on the crawler's floor level
   */
  onSnare(playerX: number, playerOnLevel: boolean): CrawlerAction {
    if (!this.alive) return 'none';
    const dx = playerX - this.x;
    const chasing = playerOnLevel && Math.abs(dx) <= this.o.aggroRange && Math.abs(dx) > 2;
    if (chasing) this.dir = dx > 0 ? 1 : -1;

    const nx = this.x + this.dir * this.o.hopPx;
    if (nx < this.o.minX || nx > this.o.maxX) {
      if (chasing) return 'none'; // edge of its floor: wait there, facing the player
      this.dir = this.dir === 1 ? -1 : 1;
      return 'turn';
    }
    this.x = nx;
    return 'hop';
  }

  takeHit(damage: number): CrawlerHitResult {
    if (!this.alive) return 'ignored';
    this.hp = Math.max(0, this.hp - damage);
    if (this.hp === 0) {
      this.alive = false;
      return 'killed';
    }
    return 'damaged';
  }
}
