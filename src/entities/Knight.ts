import Phaser from 'phaser';
import { KNIGHT, PALETTE } from '../config';
import { MetronomeKnight, type KnightAction } from '../core/MetronomeKnight';
import { KNIGHT_FRAME, type KnightFrame } from '../gfx/Textures';

const BODY_W = 14;
const BODY_H = 24;

/**
 * Phaser view of the Armored Metronome Knight. All decisions come from the
 * framework-free `MetronomeKnight`; this class only moves sprites when told
 * that a kick drum has sounded.
 */
export class Knight {
  readonly brain: MetronomeKnight;
  readonly sprite: Phaser.Physics.Arcade.Image;
  private shieldImg: Phaser.GameObjects.Image | null;
  private pendulum: Phaser.GameObjects.Image;
  private poseTimer = 0;
  private strikeTimer = 0;
  private readonly scene: Phaser.Scene;

  constructor(scene: Phaser.Scene, x: number, floorY: number, minX: number, maxX: number) {
    this.scene = scene;
    this.brain = new MetronomeKnight({
      x,
      minX,
      maxX,
      hp: KNIGHT.hp,
      stepPx: KNIGHT.stepPx,
      chaseStepPx: KNIGHT.chaseStepPx,
      aggroRange: KNIGHT.aggroRange,
      strikeRange: KNIGHT.strikeRange,
      staggerKicks: KNIGHT.staggerKicks,
      strikesPerWindup: KNIGHT.strikesPerWindup,
    });
    this.sprite = scene.physics.add.image(x, floorY, 'knight', 'idle').setDepth(22);
    const body = this.sprite.body as Phaser.Physics.Arcade.Body;
    body.setAllowGravity(false).setImmovable(true);
    body.setSize(BODY_W, BODY_H);
    this.pendulum = scene.add.image(x, floorY - 22, 'pendulum').setOrigin(0.5, 1).setDepth(21);
    this.shieldImg = scene.add.image(x, floorY - 11, 'knight-shield').setDepth(23);
    this.applyFacing();
  }

  get x(): number {
    return this.sprite.x;
  }

  get alive(): boolean {
    return this.brain.alive;
  }

  /** World-space hitbox of an active strike, or null. */
  get strikeZone(): Phaser.Geom.Rectangle | null {
    if (this.strikeTimer <= 0) return null;
    const d = this.brain.dir;
    const near = this.sprite.x + d * 6;
    const far = this.sprite.x + d * (6 + KNIGHT.strikeReach);
    return new Phaser.Geom.Rectangle(Math.min(near, far), this.sprite.y - BODY_H, Math.abs(far - near), BODY_H);
  }

  /** Called on every kick drum hit. */
  kick(playerX: number, playerOnLevel: boolean): KnightAction {
    const action = this.brain.onKick(playerX, playerOnLevel);
    const s = this.sprite;
    switch (action) {
      case 'step':
        this.setPose('step', 0.12);
        this.scene.tweens.add({ targets: s, x: this.brain.x, duration: 70, ease: 'Quad.out' });
        this.scene.tweens.add({ targets: s, y: s.y - 2, duration: 35, yoyo: true });
        break;
      case 'turn':
        this.applyFacing();
        this.setPose('idle', 0);
        break;
      case 'windup':
        this.setPose('windup', 99);
        s.setTintFill(PALETTE.fireLight);
        this.scene.time.delayedCall(50, () => s.clearTint());
        break;
      case 'strike':
        this.setPose('strike', 0.25);
        this.strikeTimer = KNIGHT.strikeActiveSec;
        this.scene.tweens.add({ targets: s, x: s.x + this.brain.dir * 3, duration: 50, yoyo: true });
        break;
      case 'stagger':
        this.setPose('stagger', 99);
        break;
      case 'none':
        if (this.brain.alive && !this.brain.isWindingUp && !this.brain.isStaggered) this.setPose('idle', 0);
        break;
    }
    return action;
  }

  update(dt: number, beatPosition: number): void {
    if (!this.brain.alive) return;
    this.poseTimer -= dt;
    this.strikeTimer = Math.max(0, this.strikeTimer - dt);
    if (this.poseTimer <= 0 && this.sprite.frame.name !== 'idle' && !this.brain.isStaggered) this.setPose('idle', 0);
    if (!this.brain.isStaggered && this.sprite.frame.name === 'stagger') this.setPose('idle', 0);

    const s = this.sprite;
    // The helmet's metronome rod: hits each extreme exactly on a beat.
    const sag = this.sprite.frame.name === 'stagger' ? 2 : 0;
    const swing = Number.isFinite(beatPosition) ? Math.cos(beatPosition * Math.PI) * 0.55 : 0;
    this.pendulum.setPosition(s.x, s.y - 22 + sag).setRotation(swing);
    this.shieldImg?.setPosition(Math.round(s.x + this.brain.dir * 8), s.y - 11 + sag);
  }

  /** Visual feedback when a hit bounces off the shield. */
  blockFlash(): void {
    const sh = this.shieldImg;
    if (!sh) return;
    sh.setTintFill(0xffffff);
    this.scene.time.delayedCall(60, () => sh.clearTint());
    this.scene.tweens.add({ targets: sh, x: sh.x + this.brain.dir * 2, duration: 40, yoyo: true });
  }

  /** Removes the shield sprite and returns its last position for effects. */
  dropShield(): { x: number; y: number } {
    const pos = { x: this.shieldImg?.x ?? this.x, y: this.shieldImg?.y ?? this.sprite.y - 11 };
    this.shieldImg?.destroy();
    this.shieldImg = null;
    this.setPose('stagger', 99);
    return pos;
  }

  hitFlash(): void {
    this.sprite.setTintFill(0xffffff);
    this.scene.time.delayedCall(60, () => this.sprite.active && this.sprite.clearTint());
  }

  die(onDone: () => void): void {
    const s = this.sprite;
    (s.body as Phaser.Physics.Arcade.Body).enable = false;
    this.setPose('stagger', 99);
    s.setTint(PALETTE.purpleLight);
    this.scene.tweens.add({
      targets: [s, this.pendulum],
      alpha: 0,
      y: '+=4',
      angle: this.brain.dir * -12,
      duration: 600,
      ease: 'Quad.in',
      onComplete: () => {
        s.destroy();
        this.pendulum.destroy();
        onDone();
      },
    });
  }

  private setPose(frame: KnightFrame, holdSec: number): void {
    this.sprite.setFrame(frame);
    this.poseTimer = holdSec;
  }

  /** Flipping must keep the body centred on the same x, so origin and body offset flip too. */
  private applyFacing(): void {
    const { w, h, bodyX } = KNIGHT_FRAME;
    const left = this.brain.dir < 0;
    const cx = left ? w - bodyX : bodyX;
    this.sprite.setFlipX(left).setOrigin(cx / w, 1);
    (this.sprite.body as Phaser.Physics.Arcade.Body).setOffset(cx - BODY_W / 2, h - BODY_H);
    this.shieldImg?.setFlipX(left);
  }
}
