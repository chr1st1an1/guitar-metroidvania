import Phaser from 'phaser';
import { HURT, PLAYER } from '../config';
import { resolveHeroLook, type HeroLook, type HeroPose } from '../gfx/HeroSprites';
import type { HeroFrame } from '../gfx/Textures';

export interface MoveInput {
  dir: -1 | 0 | 1;
  jumpPressed: boolean;
  jumpHeld: boolean;
}

/**
 * The guitarist. Handles platforming feel only (acceleration, coyote time,
 * jump buffering, variable jump height) — combat lives in the scene/combat code.
 */
export class Player extends Phaser.Physics.Arcade.Sprite {
  facing: 1 | -1 = 1;
  private coyote = 0;
  private jumpBuffer = 0;
  private attackPose = 0;
  private runDistance = 0;
  private wasGrounded = true;
  private jumpHeldLast = false;
  private stun = 0;
  private invuln = 0;
  private look: HeroLook | null = null;
  /** While dead the hero ignores input and just falls/slides. */
  dead = false;
  onLand?: (impactSpeed: number) => void;

  constructor(scene: Phaser.Scene, x: number, y: number) {
    super(scene, x, y, 'hero', 'idle0');
    scene.add.existing(this);
    scene.physics.add.existing(this);
    this.setOrigin(0.5, 1);
    const body = this.arcadeBody;
    this.applyLook(resolveHeroLook(scene, 'idle', 'idle0'));
    body.setMaxVelocityY(PLAYER.maxFall);
    body.setCollideWorldBounds(true);
  }

  get arcadeBody(): Phaser.Physics.Arcade.Body {
    return this.body as Phaser.Physics.Arcade.Body;
  }

  /** Height of the hitbox in world pixels (for placing effects above the head). */
  get heightPx(): number {
    return this.arcadeBody.height;
  }

  get grounded(): boolean {
    const b = this.arcadeBody;
    return b.blocked.down || b.touching.down;
  }

  get isInvulnerable(): boolean {
    return this.invuln > 0;
  }

  /** Knocks the player away from `fromX`. Returns false if still invulnerable. */
  hurt(fromX: number): boolean {
    if (this.invuln > 0) return false;
    const dir = this.x < fromX ? -1 : 1;
    this.arcadeBody.setVelocity(dir * HURT.knockbackX, -HURT.knockbackY);
    this.stun = HURT.stunSec;
    this.invuln = HURT.invulnSec;
    return true;
  }

  /** Brings the hero back at (x, y) with a grace period of invulnerability. */
  respawn(x: number, y: number, invulnSec: number): void {
    this.dead = false;
    this.arcadeBody.reset(x, y);
    this.stun = 0;
    this.invuln = invulnSec;
    this.clearTint();
    this.setAlpha(1);
  }

  strikePose(): void {
    this.attackPose = PLAYER.attackPoseSec;
  }

  step(dt: number, input: MoveInput, beatPhase: number): void {
    const body = this.arcadeBody;
    const grounded = this.grounded;

    if (grounded && !this.wasGrounded) this.onLand?.(body.velocity.y);
    this.wasGrounded = grounded;

    this.invuln = Math.max(0, this.invuln - dt);
    this.stun = Math.max(0, this.stun - dt);
    // Blink while invulnerable.
    if (!this.dead) this.setAlpha(this.invuln > 0 && Math.floor(this.invuln * 20) % 2 === 0 ? 0.35 : 1);
    if (this.stun > 0 || this.dead) input = { dir: 0, jumpPressed: false, jumpHeld: false };

    // --- horizontal: accelerate toward target speed, drag to stop
    let vx = body.velocity.x;
    if (this.stun > 0 || this.dead) {
      // Knockback / dead: keep momentum, no control (drag still slows a dead hero down).
      if (this.dead && grounded) vx = approach(vx, 0, PLAYER.dragGround * dt);
    } else if (input.dir !== 0) {
      const accel = grounded ? PLAYER.accelGround : PLAYER.accelAir;
      const target = input.dir * PLAYER.maxSpeed;
      // Turning around on the ground is snappier.
      const turnBoost = Math.sign(vx) !== input.dir && grounded ? 2 : 1;
      vx = approach(vx, target, accel * turnBoost * dt);
      this.facing = input.dir;
    } else {
      vx = approach(vx, 0, (grounded ? PLAYER.dragGround : PLAYER.dragAir) * dt);
    }
    body.setVelocityX(vx);

    // --- jumping
    this.coyote = grounded ? PLAYER.coyoteSec : Math.max(0, this.coyote - dt);
    this.jumpBuffer = input.jumpPressed ? PLAYER.jumpBufferSec : Math.max(0, this.jumpBuffer - dt);
    if (this.jumpBuffer > 0 && this.coyote > 0) {
      body.setVelocityY(-PLAYER.jumpVelocity);
      this.jumpBuffer = 0;
      this.coyote = 0;
    }
    if (this.stun === 0 && this.jumpHeldLast && !input.jumpHeld && body.velocity.y < 0) {
      body.setVelocityY(body.velocity.y * PLAYER.jumpCut);
    }
    this.jumpHeldLast = input.jumpHeld;

    // --- animation
    this.attackPose = Math.max(0, this.attackPose - dt);
    this.setFlipX(this.facing < 0);
    // Priority: attack > jump (airborne) > run (moving on the ground) > idle.
    // `frame` is only used by the procedural fallback sprite, which has more poses than the PNGs.
    let pose: HeroPose;
    let frame: HeroFrame;
    if (this.attackPose > 0) {
      pose = 'attack';
      frame = 'attack';
    } else if (!grounded) {
      pose = 'jump';
      frame = body.velocity.y < 0 ? 'jump' : 'fall';
    } else if (Math.abs(vx) > 12) {
      pose = 'run';
      this.runDistance += Math.abs(vx) * dt;
      frame = (['run0', 'run1', 'run2', 'run3'] as const)[Math.floor(this.runDistance / 9) % 4];
    } else {
      pose = 'idle';
      // Head-bang to the beat while idle (fallback sprite only).
      frame = beatPhase < 0.35 ? 'idle1' : 'idle0';
    }
    this.applyLook(resolveHeroLook(this.scene, pose, frame));
  }

  /**
   * Switches to new art: a still texture or a looping animation. The origin sits on the
   * art's foot line, and the hitbox keeps the same size in world units with its bottom there,
   * so changing pose never moves the hero's feet.
   */
  private applyLook(look: HeroLook): void {
    const prev = this.look;
    const id = (l: HeroLook) => `${l.anim ?? l.key}|${l.frame ?? ''}`;
    if (prev && id(prev) === id(look)) return;
    this.look = look;
    if (look.anim) {
      this.play(look.anim, true);
    } else {
      this.anims.stop();
      this.setTexture(look.key, look.frame);
    }
    this.setScale(look.scale);
    const fw = this.frame.width;
    const fh = this.frame.height;
    this.setOrigin(0.5, look.footY / fh);
    const w = look.body.w / look.scale;
    const h = look.body.h / look.scale;
    const body = this.arcadeBody;
    body.setSize(w, h, false);
    body.setOffset((fw - w) / 2, look.footY - h);
  }
}

function approach(v: number, target: number, delta: number): number {
  return v < target ? Math.min(v + delta, target) : Math.max(v - delta, target);
}
