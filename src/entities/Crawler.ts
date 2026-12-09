import Phaser from 'phaser';
import { CRAWLER, PALETTE } from '../config';
import { SnareCrawler, type CrawlerAction } from '../core/SnareCrawler';
import { CRAWLER_FRAME } from '../gfx/Textures';

const BODY_W = 12;
const BODY_H = 9;
/** Hop animation: duration and arc height (it lands well before the next snare). */
const HOP_MS = 180;
const HOP_ARC = 10;

/**
 * Phaser view of the Snare Crawler. All decisions come from the framework-free
 * `SnareCrawler`; this class only animates them when a snare drum sounds.
 */
export class Crawler {
  readonly brain: SnareCrawler;
  readonly sprite: Phaser.Physics.Arcade.Image;
  private readonly scene: Phaser.Scene;
  private readonly floorY: number;

  constructor(scene: Phaser.Scene, x: number, floorY: number, minX: number, maxX: number) {
    this.scene = scene;
    this.floorY = floorY;
    this.brain = new SnareCrawler({ x, minX, maxX, hp: CRAWLER.hp, hopPx: CRAWLER.hopPx, aggroRange: CRAWLER.aggroRange });
    this.sprite = scene.physics.add.image(x, floorY, 'crawler', 'idle').setOrigin(0.5, 1).setDepth(22);
    const body = this.sprite.body as Phaser.Physics.Arcade.Body;
    body.setAllowGravity(false).setImmovable(true);
    body.setSize(BODY_W, BODY_H).setOffset((CRAWLER_FRAME.w - BODY_W) / 2, CRAWLER_FRAME.h - BODY_H);
    this.applyFacing();
  }

  get x(): number {
    return this.sprite.x;
  }

  get alive(): boolean {
    return this.brain.alive;
  }

  /** Called on every snare drum hit. */
  snare(playerX: number, playerOnLevel: boolean): CrawlerAction {
    const action = this.brain.onSnare(playerX, playerOnLevel);
    const s = this.sprite;
    this.applyFacing();
    if (action === 'hop') {
      s.setFrame('hop');
      this.scene.tweens.add({ targets: s, x: this.brain.x, duration: HOP_MS, ease: 'Linear' });
      this.scene.tweens.add({
        targets: s,
        y: this.floorY - HOP_ARC,
        duration: HOP_MS / 2,
        ease: 'Quad.out',
        yoyo: true,
        onComplete: () => s.active && s.setFrame('idle'),
      });
    } else {
      // Still twitches on the snare so the beat is readable.
      this.scene.tweens.add({ targets: s, scaleY: { from: 0.8, to: 1 }, duration: 120 });
    }
    return action;
  }

  hitFlash(): void {
    this.sprite.setTintFill(0xffffff);
    this.scene.time.delayedCall(60, () => this.sprite.active && this.sprite.clearTint());
  }

  die(onDone: () => void): void {
    const s = this.sprite;
    (s.body as Phaser.Physics.Arcade.Body).enable = false;
    this.scene.tweens.killTweensOf(s);
    s.setTint(PALETTE.purpleLight);
    this.scene.tweens.add({
      targets: s,
      alpha: 0,
      y: s.y - 12,
      angle: this.brain.dir * -180,
      duration: 450,
      ease: 'Quad.out',
      onComplete: () => {
        s.destroy();
        onDone();
      },
    });
  }

  private applyFacing(): void {
    this.sprite.setFlipX(this.brain.dir < 0);
  }
}
