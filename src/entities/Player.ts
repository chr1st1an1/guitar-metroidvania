import Phaser from 'phaser';
import { HURT, PLAYER } from '../config';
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
  onLand?: (impactSpeed: number) => void;

  constructor(scene: Phaser.Scene, x: number, y: number) {
    super(scene, x, y, 'hero', 'idle0');
    scene.add.existing(this);
    scene.physics.add.existing(this);
    this.setOrigin(0.5, 1);
    const body = this.arcadeBody;
    body.setSize(8, 21);
    body.setOffset(4, 3);
    body.setMaxVelocityY(PLAYER.maxFall);
    body.setCollideWorldBounds(true);
  }

  get arcadeBody(): Phaser.Physics.Arcade.Body {
    return this.body as Phaser.Physics.Arcade.Body;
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
    this.setAlpha(this.invuln > 0 && Math.floor(this.invuln * 20) % 2 === 0 ? 0.35 : 1);
    if (this.stun > 0) input = { dir: 0, jumpPressed: false, jumpHeld: false };

    // --- horizontal: accelerate toward target speed, drag to stop
    let vx = body.velocity.x;
    if (this.stun > 0) {
      // Knockback: keep momentum, no control.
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
    let frame: HeroFrame;
    if (this.attackPose > 0) frame = 'attack';
    else if (!grounded) frame = body.velocity.y < 0 ? 'jump' : 'fall';
    else if (Math.abs(vx) > 12) {
      this.runDistance += Math.abs(vx) * dt;
      frame = (['run0', 'run1', 'run2', 'run3'] as const)[Math.floor(this.runDistance / 9) % 4];
    } else {
      // Head-bang to the beat while idle.
      frame = beatPhase < 0.35 ? 'idle1' : 'idle0';
    }
    this.setFrame(frame);
  }
}

function approach(v: number, target: number, delta: number): number {
  return v < target ? Math.min(v + delta, target) : Math.max(v - delta, target);
}
