import Phaser from 'phaser';
import { CAMERA, COMBAT, CRAWLER, GAIN, GAME_HEIGHT, GAME_WIDTH, HURT, KNIGHT, PALETTE, PLAYER, PLAYER_HEALTH, RHYTHM, TILE, WORLD1 } from '../config';
import { getSynth, type GuitarSynth } from '../audio/GuitarSynth';
import { AttackGate } from '../core/AttackGate';
import { STEPS_PER_BEAT, isKickStep, isSnareStep } from '../core/DrumPattern';
import { Groove } from '../core/Groove';
import { Health } from '../core/Health';
import { RhythmEngine, type HitResult } from '../core/RhythmEngine';
import { TEST_ROOM, TEST_ROOM_SIGNS } from '../data/testRoom';
import { Crawler } from '../entities/Crawler';
import { Knight } from '../entities/Knight';
import { Player } from '../entities/Player';
import { fallbackTile, terrainTile } from '../data/terrain';
import { pixelText } from '../gfx/PixelFont';
import { ParallaxBackground } from '../gfx/Parallax';
import { Hud } from './ui/Hud';
import { pin, setupCamera } from './view';
import { KeyDebug } from './ui/KeyDebug';
import { RhythmBar } from './ui/RhythmBar';

type WaveKind = 'clean' | 'beat' | 'charged';

interface WaveData {
  kind: WaveKind;
  damage: number;
  breaker: boolean;
  life: number;
  hit: Set<Phaser.GameObjects.GameObject>;
}

interface AttackEvent {
  type: 'down' | 'up';
  time: number;
}

const ATTACK_CODES = new Set(['KeyJ', 'KeyX']);
const DUMMY_HP = 40;
/** Hero tint while the guitar is jammed after a miss. */
const MISS_TINT = 0xff8080;

/** World 1 vertical slice: one room, a Distortion pedal and a cracked barrier. */
export class TestRoomScene extends Phaser.Scene {
  private synth!: GuitarSynth;
  private engine!: RhythmEngine;
  private groove!: Groove;
  private player!: Player;
  private layer!: Phaser.Tilemaps.TilemapLayer;
  private bg!: ParallaxBackground;
  private waves!: Phaser.Physics.Arcade.Group;
  private cracked!: Phaser.Physics.Arcade.StaticGroup;
  private dummies!: Phaser.Physics.Arcade.StaticGroup;
  private pedal?: Phaser.Physics.Arcade.Image;
  private gate!: Phaser.GameObjects.Image;
  private aura!: Phaser.GameObjects.Image;
  private hud!: Hud;
  private bar!: RhythmBar;
  private beatTargets: { amps: Phaser.GameObjects.Image[]; flames: Phaser.GameObjects.Image[]; glows: Phaser.GameObjects.Arc[] } = {
    amps: [],
    flames: [],
    glows: [],
  };

  private keys!: {
    left: Phaser.Input.Keyboard.Key[];
    right: Phaser.Input.Keyboard.Key[];
    jump: Phaser.Input.Keyboard.Key[];
  };
  private attackQueue: AttackEvent[] = [];
  private attackHeld = false;
  private chargeStart: number | null = null;
  /**
   * Time of a press that arrived while the guitar was locked (with Distortion). It is decided on
   * release: held long enough it becomes a charged attack, a short tap is a too-fast/jammed press.
   */
  private lockedPress: number | null = null;
  private hasDistortion = false;
  private barrierBroken = false;
  private finished = false;
  private riffStep = 0;
  private hintCooldown = 0;
  private knights: Knight[] = [];
  private crawlers: Crawler[] = [];
  private checkpoints: { x: number; y: number; glow: Phaser.GameObjects.Arc; reached: boolean }[] = [];
  private attackGate!: AttackGate;
  private health!: Health;
  private spawnPoint = { x: 0, y: 0 };
  private deadClickCooldown = 0;
  private pollDrumSteps: () => number[] = () => [];
  private bannerItems: Phaser.GameObjects.GameObject[] = [];
  private judgeText?: Phaser.GameObjects.BitmapText;

  constructor() {
    super('TestRoom');
  }

  create(): void {
    this.resetState();
    this.synth = getSynth();
    this.engine = new RhythmEngine(this.synth.clock, {
      bpm: WORLD1.bpm,
      hitWindowMs: RHYTHM.hitWindowMs,
      beatsPerBar: RHYTHM.beatsPerBar,
    });
    this.synth.setUserOffsetMs(RHYTHM.audioOffsetMs);
    this.groove = new Groove(GAIN);
    this.health = new Health(PLAYER_HEALTH.max);
    this.attackGate = new AttackGate(this.engine, { jamSec: COMBAT.offBeatJamSec });

    const worldW = TEST_ROOM[0].length * TILE;
    const worldH = TEST_ROOM.length * TILE;
    this.physics.world.setBounds(0, 0, worldW, worldH);

    this.bg = new ParallaxBackground(this);
    this.buildTilemap();
    this.buildObjects();

    this.waves = this.physics.add.group({ allowGravity: false });
    this.setupColliders();
    this.setupInput();

    const cam = this.cameras.main;
    cam.setBounds(0, 0, worldW, worldH);
    setupCamera(cam);
    cam.startFollow(this.player, true, CAMERA.lerpX, CAMERA.lerpY, 0, CAMERA.offsetY);
    cam.fadeIn(300, 7, 6, 10);

    this.hud = new Hud(this, this.engine, this.groove, this.health, WORLD1.name);
    this.bar = new RhythmBar(this, this.engine);
    new KeyDebug(this);

    this.engine.start(RHYTHM.leadInSec);
    this.pollDrumSteps = this.engine.createStepPoller(STEPS_PER_BEAT);
    this.synth.startDrums(this.engine);

    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => this.teardown());
  }

  private resetState(): void {
    this.attackQueue = [];
    this.attackHeld = false;
    this.chargeStart = null;
    this.lockedPress = null;
    this.hasDistortion = false;
    this.barrierBroken = false;
    this.finished = false;
    this.riffStep = 0;
    this.hintCooldown = 0;
    this.beatTargets = { amps: [], flames: [], glows: [] };
    this.knights = [];
    this.crawlers = [];
    this.checkpoints = [];
    this.pedal = undefined;
    this.bannerItems = [];
    this.judgeText = undefined;
  }

  // ------------------------------------------------------------------ world

  private isSolid(r: number, c: number): boolean {
    const row = TEST_ROOM[r];
    return !!row && row[c] === '#';
  }

  private buildTilemap(): void {
    // Collision layer on the 16x16 cell grid (procedural tiles, visible only as the fallback).
    const data = TEST_ROOM.map((row, r) => [...row].map((ch, c) => (ch === '#' ? fallbackTile(TEST_ROOM, r, c) : -1)));
    const map = this.make.tilemap({ data, tileWidth: TILE, tileHeight: TILE });
    const tiles = map.addTilesetImage('tiles', 'tiles', TILE, TILE, 0, 0);
    if (!tiles) throw new Error('tileset missing');
    const layer = map.createLayer(0, tiles, 0, 0);
    if (!layer) throw new Error('layer missing');
    layer.setDepth(10);
    layer.setCollisionByExclusion([-1]);
    this.layer = layer;
    if (this.textures.exists('terrain')) {
      layer.setVisible(false);
      this.buildTerrainArt();
    }
  }

  /** World 1 art: 32x32 dual-grid tiles at scale 0.5 on the cell corners (see data/terrain.ts). */
  private buildTerrainArt(): void {
    const art = TILE * 2;
    const data: number[][] = [];
    for (let vr = 0; vr <= TEST_ROOM.length; vr++) {
      const row: number[] = [];
      for (let vc = 0; vc <= TEST_ROOM[0].length; vc++) row.push(terrainTile(TEST_ROOM, vr, vc) || -1);
      data.push(row);
    }
    const map = this.make.tilemap({ data, tileWidth: art, tileHeight: art });
    const tiles = map.addTilesetImage('terrain', 'terrain', art, art, 0, 0);
    if (!tiles) throw new Error('terrain tileset missing');
    const layer = map.createLayer(0, tiles, -TILE / 2, -TILE / 2);
    if (!layer) throw new Error('terrain layer missing');
    layer.setScale(TILE / art).setDepth(10);
  }

  private buildObjects(): void {
    this.cracked = this.physics.add.staticGroup();
    this.dummies = this.physics.add.staticGroup();
    let spawn = { x: 64, y: 13 * TILE };

    TEST_ROOM.forEach((row, r) => {
      [...row].forEach((ch, c) => {
        const x = c * TILE;
        const y = r * TILE;
        switch (ch) {
          case 'S':
            spawn = { x: x + TILE / 2, y: y + TILE };
            break;
          case 'C': {
            const block = this.cracked.create(x + TILE / 2, y + TILE / 2, 'cracked') as Phaser.Physics.Arcade.Image;
            block.setScale(TILE / block.width).setDepth(12).refreshBody(); // 32x32 World 1 art or 16x16 fallback
            break;
          }
          case 'D': {
            const d = this.dummies.create(x + TILE / 2, y + TILE, 'dummy') as Phaser.Physics.Arcade.Sprite;
            d.setOrigin(0.5, 1).refreshBody();
            d.setDepth(20).setData('hp', DUMMY_HP);
            break;
          }
          case 'A': {
            const amp = this.add.image(x, y + TILE, 'amp').setOrigin(0, 1).setDepth(8);
            this.beatTargets.amps.push(amp);
            break;
          }
          case 'T':
            this.addTorch(x + TILE / 2, y + TILE / 2);
            break;
          case 'P': {
            this.add.image(x + TILE / 2, y + TILE, 'pedestal').setOrigin(0.5, 1).setDepth(15);
            const glow = this.add.circle(x + TILE / 2, y + 2, 18, PALETTE.fire, 0.12).setDepth(5);
            glow.setBlendMode(Phaser.BlendModes.ADD);
            this.beatTargets.glows.push(glow);
            this.pedal = this.physics.add.image(x + TILE / 2, y - 2, 'pedal').setDepth(16).setData('baseY', y - 2);
            (this.pedal.body as Phaser.Physics.Arcade.Body).setAllowGravity(false);
            break;
          }
          case 'K':
            this.spawnKnight(r, c);
            break;
          case 'N':
            this.spawnCrawler(r, c);
            break;
          case 'R': {
            this.add.image(x + TILE / 2, y + TILE, 'pedestal').setOrigin(0.5, 1).setDepth(15).setTint(PALETTE.purpleLight);
            const glow = this.add.circle(x + TILE / 2, y + 2, 14, PALETTE.purple, 0.15).setDepth(5);
            glow.setBlendMode(Phaser.BlendModes.ADD);
            this.checkpoints.push({ x: x + TILE / 2, y: y + TILE, glow, reached: false });
            break;
          }
          case 'E':
            this.gate = this.add.image(x, y + TILE, 'gate').setOrigin(0, 1).setDepth(7);
            break;
        }
      });
    });

    for (const s of TEST_ROOM_SIGNS) {
      pixelText(this, s.col * TILE, s.row * TILE, s.text, PALETTE.steel).setDepth(6).setAlpha(0.85);
    }

    this.spawnPoint = spawn;
    this.player = new Player(this, spawn.x, spawn.y);
    this.player.setDepth(30);
    this.player.onLand = (vy) => {
      if (vy > 250) {
        this.synth.playThud();
        this.dust(this.player.x, this.player.y, 4);
      }
    };
    this.aura = this.add.image(0, 0, 'ring').setDepth(29).setVisible(false).setBlendMode(Phaser.BlendModes.ADD);
  }

  private addTorch(x: number, y: number): void {
    this.add.image(x, y + 4, 'sconce').setDepth(6);
    const glow = this.add.circle(x, y - 4, 22, PALETTE.fire, 0.08).setDepth(4).setBlendMode(Phaser.BlendModes.ADD);
    const flame = this.add.image(x, y + 1, 'flame').setOrigin(0.5, 1).setDepth(7);
    this.beatTargets.flames.push(flame);
    this.beatTargets.glows.push(glow);
  }

  private setupColliders(): void {
    this.physics.add.collider(this.player, this.layer);
    this.physics.add.collider(this.player, this.cracked);

    this.physics.add.collider(this.waves, this.layer, (w) => this.killWave(w as Phaser.Physics.Arcade.Image, true));
    this.physics.add.overlap(this.waves, this.cracked, (w, block) =>
      this.waveHitsBarrier(w as Phaser.Physics.Arcade.Image, block as Phaser.Physics.Arcade.Image),
    );
    for (const k of this.knights) {
      // Phaser may pass the pair in either order (group vs single body), so pick the wave explicitly.
      this.physics.add.overlap(this.waves, k.sprite, (a, b) =>
        this.waveHitsKnight((a === k.sprite ? b : a) as Phaser.Physics.Arcade.Image, k),
      );
      this.physics.add.overlap(this.player, k.sprite, () => this.hurtPlayer(k.x, 'CLANG!', KNIGHT.contactDamage));
    }
    for (const c of this.crawlers) {
      this.physics.add.overlap(this.waves, c.sprite, (a, b) =>
        this.waveHitsCrawler((a === c.sprite ? b : a) as Phaser.Physics.Arcade.Image, c),
      );
      this.physics.add.overlap(this.player, c.sprite, () => c.alive && this.hurtPlayer(c.x, 'BITTEN!', CRAWLER.contactDamage));
    }
    this.physics.add.overlap(this.waves, this.dummies, (w, d) =>
      this.waveHitsDummy(w as Phaser.Physics.Arcade.Image, d as Phaser.Physics.Arcade.Sprite),
    );
    if (this.pedal) {
      this.physics.add.overlap(this.player, this.pedal, () => this.collectPedal());
    }
  }

  // ------------------------------------------------------------------ input

  private readonly onKeyDown = (e: KeyboardEvent): void => {
    if (!ATTACK_CODES.has(e.code) || e.repeat) return;
    this.attackQueue.push({ type: 'down', time: this.synth.eventTimeToClock(e.timeStamp) });
  };

  private readonly onKeyUp = (e: KeyboardEvent): void => {
    if (!ATTACK_CODES.has(e.code)) return;
    this.attackQueue.push({ type: 'up', time: this.synth.eventTimeToClock(e.timeStamp) });
  };

  private setupInput(): void {
    const kb = this.input.keyboard;
    if (!kb) throw new Error('Keyboard input unavailable');
    const K = Phaser.Input.Keyboard.KeyCodes;
    const add = (...codes: number[]) => codes.map((c) => kb.addKey(c));
    this.keys = {
      left: add(K.LEFT, K.A),
      right: add(K.RIGHT, K.D),
      // K: jump under the right hand next to J (attack) — avoids keyboard ghosting of arrows + Space + J.
      jump: add(K.SPACE, K.W, K.UP, K.Z, K.K),
    };
    kb.addCapture([K.SPACE, K.UP, K.DOWN, K.LEFT, K.RIGHT]);
    kb.on('keydown-R', () => this.scene.restart());
    // Attack timing is taken from raw DOM event timestamps (not the next frame) for accuracy.
    window.addEventListener('keydown', this.onKeyDown);
    window.addEventListener('keyup', this.onKeyUp);
  }

  private teardown(): void {
    window.removeEventListener('keydown', this.onKeyDown);
    window.removeEventListener('keyup', this.onKeyUp);
    this.synth.stopDrums();
  }

  // ------------------------------------------------------------------ loop

  update(_time: number, deltaMs: number): void {
    const dt = Math.min(deltaMs / 1000, 1 / 20);
    const anyDown = (ks: Phaser.Input.Keyboard.Key[]) => ks.some((k) => k.isDown);
    const anyJustDown = (ks: Phaser.Input.Keyboard.Key[]) => ks.some((k) => Phaser.Input.Keyboard.JustDown(k));

    const dir = ((anyDown(this.keys.right) ? 1 : 0) - (anyDown(this.keys.left) ? 1 : 0)) as -1 | 0 | 1;
    this.player.step(dt, { dir, jumpPressed: anyJustDown(this.keys.jump), jumpHeld: anyDown(this.keys.jump) }, this.engine.phase());

    this.processAttacks();
    this.updateCharge();
    this.updateLock(dt);
    this.updateWaves(dt);

    for (const b of this.engine.pollBeats()) this.onBeat(b);
    for (const step of this.pollDrumSteps()) {
      if (isKickStep(step)) this.onKick();
      if (isSnareStep(step)) this.onSnare();
    }
    this.updateKnights(dt);
    this.updateCheckpoints();

    this.groove.update(dt);
    this.hintCooldown = Math.max(0, this.hintCooldown - dt);
    this.bg.update(this.cameras.main);
    this.hud.update(dt);
    this.bar.update(dt);

    if (this.pedal?.active) {
      // Pedal bobs in time with the music.
      const baseY = this.pedal.getData('baseY') as number;
      this.pedal.y = baseY - Math.round(Math.sin((1 - this.engine.phase()) * Math.PI) * 2);
    }

    if (this.barrierBroken && !this.finished && this.player.x > this.gate.x + 4 && this.player.x < this.gate.x + 28) {
      this.finish();
    }
  }

  private onBeat(beat: number): void {
    const down = this.engine.isDownbeat(beat);
    for (const amp of this.beatTargets.amps) {
      this.tweens.add({ targets: amp, scaleY: { from: down ? 1.08 : 1.04, to: 1 }, duration: 180, ease: 'Quad.out' });
    }
    for (const f of this.beatTargets.flames) {
      this.tweens.add({ targets: f, scaleY: { from: down ? 1.6 : 1.3, to: 1 }, scaleX: { from: 0.8, to: 1 }, duration: 220 });
    }
    for (const g of this.beatTargets.glows) {
      this.tweens.add({ targets: g, alpha: { from: down ? 0.22 : 0.15, to: 0.07 }, duration: 300 });
    }
  }

  // ------------------------------------------------------------------ knights

  /** Patrol range (world x of the outermost tile centres) along the floor an enemy stands on. */
  private patrolRange(r: number, c: number, maxTiles: number): { lo: number; hi: number; centre: number } {
    const walkable = (col: number) => TEST_ROOM[r][col] !== '#' && TEST_ROOM[r][col] !== 'C' && this.isSolid(r + 1, col);
    let lo = c;
    let hi = c;
    while (c - lo < maxTiles && walkable(lo - 1)) lo--;
    while (hi - c < maxTiles && walkable(hi + 1)) hi++;
    const centre = (col: number) => col * TILE + TILE / 2;
    return { lo: centre(lo), hi: centre(hi), centre: centre(c) };
  }

  private spawnKnight(r: number, c: number): void {
    const p = this.patrolRange(r, c, KNIGHT.patrolTiles);
    this.knights.push(new Knight(this, p.centre, (r + 1) * TILE, p.lo, p.hi));
  }

  private spawnCrawler(r: number, c: number): void {
    const p = this.patrolRange(r, c, CRAWLER.patrolTiles);
    this.crawlers.push(new Crawler(this, p.centre, (r + 1) * TILE, p.lo, p.hi));
  }

  /** Every snare drum: each crawler hops (or turns) once. */
  private onSnare(): void {
    const p = this.player;
    for (const c of this.crawlers) {
      if (c.alive) c.snare(p.x, Math.abs(p.y - (c.sprite.body as Phaser.Physics.Arcade.Body).bottom) < 20);
    }
  }

  private updateCheckpoints(): void {
    for (const cp of this.checkpoints) {
      if (cp.reached || this.player.dead || this.player.x < cp.x) continue;
      cp.reached = true;
      this.spawnPoint = { x: cp.x, y: cp.y };
      cp.glow.setFillStyle(PALETTE.fire, 0.25);
      this.synth.playPickup();
      this.sparks(cp.x, cp.y - 12, PALETTE.purpleLight, 10, 70);
      this.floatText(cp.x, cp.y - 36, 'CHECKPOINT', PALETTE.purpleLight);
    }
  }

  private waveHitsCrawler(w: Phaser.Physics.Arcade.Image, c: Crawler): void {
    const data = w.getData('wave') as WaveData | undefined;
    if (!data || data.hit.has(c.sprite) || !c.alive) return;
    data.hit.add(c.sprite);
    const result = c.brain.takeHit(data.damage);
    if (result === 'ignored') return;
    const big = data.kind !== 'clean';
    c.hitFlash();
    this.floatText(c.x, c.sprite.y - 20, `-${data.damage}`, big ? PALETTE.gold : PALETTE.steelLight, big ? 2 : 1);
    this.sparks(c.x, c.sprite.y - 6, big ? PALETTE.fire : PALETTE.steelLight, big ? 8 : 4, 80);
    if (data.kind === 'clean') this.killWave(w, false);
    if (result === 'killed') {
      this.synth.playClink();
      this.sparks(c.x, c.sprite.y - 6, PALETTE.purpleLight, 12, 110);
      this.groove.gain = Math.min(GAIN.max, this.groove.gain + CRAWLER.gainReward);
      this.floatText(c.x, c.sprite.y - 30, 'SQUASHED!', PALETTE.fire);
      c.die(() => (this.crawlers = this.crawlers.filter((o) => o !== c)));
    }
  }

  /** Every kick drum: each knight takes exactly one action. */
  private onKick(): void {
    const p = this.player;
    for (const k of this.knights) {
      if (!k.alive) continue;
      const onLevel = Math.abs(p.y - k.sprite.y) < 20;
      const action = k.kick(p.x, onLevel);
      if (action === 'strike') this.synth.playClank();
    }
  }

  private updateKnights(dt: number): void {
    const pos = this.engine.beatPosition();
    const pb = this.player.arcadeBody;
    const playerRect = new Phaser.Geom.Rectangle(pb.x, pb.y, pb.width, pb.height);
    for (const k of this.knights) {
      k.update(dt, pos);
      const zone = k.strikeZone;
      if (zone && Phaser.Geom.Intersects.RectangleToRectangle(zone, playerRect)) this.hurtPlayer(k.x, 'SLASHED!', KNIGHT.strikeDamage);
    }
  }

  private waveHitsKnight(w: Phaser.Physics.Arcade.Image, k: Knight): void {
    const data = w.getData('wave') as WaveData | undefined;
    if (!data || data.hit.has(k.sprite) || !k.alive) return;
    data.hit.add(k.sprite);

    const result = k.brain.takeHit({ damage: data.damage, breaksShield: data.breaker });
    switch (result) {
      case 'blocked': {
        k.blockFlash();
        this.synth.playClank();
        this.sparks(k.x + k.brain.dir * 10, w.y, PALETTE.steelLight, 6, 80);
        this.floatText(k.x, k.sprite.y - 40, 'BLOCKED', PALETTE.steel);
        this.killWave(w, false);
        if (this.hintCooldown <= 0) {
          const msg = this.hasDistortion ? 'HOLD J, RELEASE ON-BEAT!' : 'ARMORED... FIND DISTORTION';
          this.floatText(this.player.x, this.player.y - this.player.heightPx - 18, msg, PALETTE.purpleLight);
          this.hintCooldown = 2.5;
        }
        break;
      }
      case 'shieldBroken': {
        const at = k.dropShield();
        this.synth.playShatter();
        for (let i = 0; i < 8; i++) {
          const sh = this.add.image(at.x, at.y + Phaser.Math.Between(-6, 6), 'shard').setDepth(40).setTint(PALETTE.steelLight);
          this.tweens.add({
            targets: sh,
            x: sh.x + Phaser.Math.Between(-40, 40),
            y: sh.y + Phaser.Math.Between(-30, 10),
            angle: Phaser.Math.Between(-360, 360),
            alpha: 0,
            duration: Phaser.Math.Between(400, 700),
            onComplete: () => sh.destroy(),
          });
        }
        this.sparks(at.x, at.y, PALETTE.purpleLight, 14, 120);
        this.cameras.main.shake(200, 0.008);
        this.floatText(k.x, k.sprite.y - 40, 'SHIELD BROKEN!', PALETTE.purpleLight);
        this.killWave(w, false);
        break;
      }
      case 'damaged':
      case 'killed': {
        const big = data.kind !== 'clean';
        k.hitFlash();
        this.floatText(k.x, k.sprite.y - 32, `-${data.damage}`, big ? PALETTE.gold : PALETTE.steelLight, big ? 2 : 1);
        this.sparks(k.x, k.sprite.y - 14, big ? PALETTE.fire : PALETTE.steelLight, big ? 10 : 4, 90);
        if (data.kind === 'clean') this.killWave(w, false);
        if (result === 'killed') {
          this.synth.playShatter();
          this.sparks(k.x, k.sprite.y - 14, PALETTE.purpleLight, 20, 140);
          this.groove.gain = Math.min(GAIN.max, this.groove.gain + KNIGHT.gainReward);
          this.floatText(k.x, k.sprite.y - 48, 'KNIGHT DOWN!', PALETTE.fire);
          k.die(() => (this.knights = this.knights.filter((o) => o !== k)));
        }
        break;
      }
      case 'ignored':
        break;
    }
  }

  private hurtPlayer(fromX: number, label: string, damage: number): void {
    if (this.player.dead || !this.player.hurt(fromX)) return;
    const taken = this.health.damage(damage);
    this.groove.penalize(HURT.gainLoss);
    this.synth.playHurt();
    this.hud.flashHealth();
    this.cameras.main.shake(120, 0.006);
    this.player.setTintFill(0xffffff);
    this.time.delayedCall(70, () => this.player.active && !this.player.dead && this.player.clearTint());
    const top = this.player.y - this.player.heightPx;
    this.floatText(this.player.x, top - 6, label, PALETTE.blood);
    this.floatText(this.player.x + this.player.facing * -14, top + 6, `-${taken}`, PALETTE.blood, 2);
    this.chargeStart = null;
    this.lockedPress = null;
    if (this.health.isDead) this.killPlayer();
  }

  /** HP reached zero: the hero collapses, then respawns at the room's spawn point (room progress is kept). */
  private killPlayer(): void {
    const p = this.player;
    p.dead = true;
    this.chargeStart = null;
    this.lockedPress = null;
    this.attackQueue = [];
    this.groove.penalize(GAIN.max);
    this.synth.playDistorted(41.2, true); // dive-bombed low chord
    p.setTint(PALETTE.blood);
    this.tweens.add({ targets: p, alpha: 0.25, duration: 700 });
    this.sparks(p.x, p.y - p.heightPx / 2, PALETTE.blood, 18, 110);
    this.cameras.main.shake(300, 0.01);
    this.banner('WIPED OUT!', 'RESPAWNING...', PALETTE.blood, PLAYER_HEALTH.respawnDelaySec * 1000);
    this.time.delayedCall(PLAYER_HEALTH.respawnDelaySec * 1000 - 300, () => this.cameras.main.fadeOut(300, 7, 6, 10));
    this.time.delayedCall(PLAYER_HEALTH.respawnDelaySec * 1000, () => this.respawnPlayer());
  }

  private respawnPlayer(): void {
    this.tweens.killTweensOf(this.player);
    this.health.reset();
    this.hud.flashHealth();
    this.player.respawn(this.spawnPoint.x, this.spawnPoint.y, PLAYER_HEALTH.respawnInvulnSec);
    this.attackGate.reset();
    this.cameras.main.fadeIn(300, 7, 6, 10);
  }

  // ------------------------------------------------------------------ combat

  private processAttacks(): void {
    while (this.attackQueue.length) {
      const ev = this.attackQueue.shift()!;
      if (this.player.dead) continue;
      if (ev.type === 'down') {
        // Anti-hold: only the key-down edge attacks (auto-repeat is filtered in onKeyDown).
        if (this.attackHeld) continue;
        this.attackHeld = true;
        // With Distortion every press starts a charge — off-beat jams and the cooldown never block it.
        if (this.hasDistortion) this.chargeStart = ev.time;
        if (this.attackGate.canAttack(ev.time)) this.fireRiff(ev.time, false);
        else if (this.hasDistortion) this.lockedPress = ev.time;
        else this.blockedPress(ev.time);
      } else {
        this.attackHeld = false;
        const charged = this.chargeStart !== null && ev.time - this.chargeStart >= PLAYER.chargeSec;
        // A full charge always fires (judged on release); a short tap while locked keeps the anti-mash penalty.
        if (charged) this.fireRiff(ev.time, true);
        else if (this.lockedPress !== null) this.blockedPress(this.lockedPress);
        this.chargeStart = null;
        this.lockedPress = null;
      }
    }
  }

  private updateCharge(): void {
    if (this.chargeStart === null) {
      this.aura.setVisible(false);
      return;
    }
    const held = this.engine.now() - this.chargeStart;
    const ready = held >= PLAYER.chargeSec;
    const phase = this.engine.phase();
    // While ready the aura breathes with the beat: release when it is smallest/brightest.
    const s = ready ? 0.7 + phase * 0.6 : 0.5 + (held / PLAYER.chargeSec) * 0.3;
    this.aura
      .setVisible(held > 0.08)
      .setPosition(this.player.x, this.player.y - this.player.heightPx / 2)
      .setScale(s)
      .setTint(ready ? PALETTE.fire : PALETTE.purpleLight)
      .setAlpha(ready ? 1 - phase * 0.7 : 0.6);
    if (ready && Math.random() < 0.35) {
      this.sparks(this.player.x + Phaser.Math.Between(-8, 8), this.player.y - Phaser.Math.Between(4, this.player.heightPx), PALETTE.fireLight, 1, 20);
    }
  }

  private fireRiff(time: number, charged: boolean): HitResult {
    const hit = this.engine.judge(time);
    const on = hit.judgement === 'ON_BEAT';
    this.groove.register(hit, charged);
    this.attackGate.register(hit);
    const note = this.synth.noteFor(on ? this.riffStep++ : this.riffStep);

    let kind: WaveKind;
    let damage: number;
    if (charged) {
      kind = on ? 'charged' : 'clean';
      damage = on ? COMBAT.chargedOnBeatDamage : COMBAT.chargedOffBeatDamage;
      if (on) this.synth.playDistorted(note / 2, true);
      else {
        this.synth.playFizzle(note);
        this.synth.playMuted(note);
      }
    } else {
      kind = on ? 'beat' : 'clean';
      damage = COMBAT.baseDamage * (on ? COMBAT.onBeatMultiplier : 1);
      if (on) this.synth.playDistorted(note);
      else this.synth.playMuted(note);
    }

    this.player.strikePose();
    this.spawnWave(kind, damage, charged && on);
    this.bar.showHit(hit, charged);
    this.judgementPopup(hit, charged);

    if (charged && on) this.cameras.main.shake(140, 0.006);
    else if (on) this.cameras.main.shake(60, 0.002);
    if (!on) this.missEffect();
    if (charged && !on && this.hintCooldown <= 0) {
      this.floatText(this.player.x, this.player.y - this.player.heightPx - 18, 'RELEASE ON THE BEAT!', PALETTE.steelLight);
      this.hintCooldown = 2;
    }
    return hit;
  }

  /** Off-beat: the guitar jams — red flash, sparks from the strings, the hero tinted until it unlocks. */
  private missEffect(): void {
    const p = this.player;
    const gx = p.x + p.facing * 8;
    const gy = p.y - p.heightPx * 0.45;
    this.sparks(gx, gy, PALETTE.blood, 8, 70);
    this.sparks(gx, gy, PALETTE.fire, 4, 50);
    p.setTintFill(PALETTE.blood);
    this.time.delayedCall(70, () => p.active && p.setTint(MISS_TINT));
  }

  /**
   * Attack pressed while locked. Too soon after a hit (still in the one-per-beat cooldown) it
   * counts as a miss and jams the guitar; while already jammed it only gives a dead click.
   */
  private blockedPress(time: number): void {
    if (this.attackGate.pressWhileLocked(time) === 'jam') {
      this.groove.penalize(0); // breaks the combo
      this.synth.playMuted(this.synth.noteFor(this.riffStep));
      this.missEffect();
      this.judgeText?.destroy();
      this.judgeText = this.floatText(this.player.x, this.player.y - this.player.heightPx - 6, 'TOO FAST!', PALETTE.blood);
      return;
    }
    if (this.deadClickCooldown > 0) return;
    this.deadClickCooldown = 0.15;
    this.synth.playDeadClick();
    this.floatText(this.player.x, this.player.y - this.player.heightPx - 18, 'JAMMED!', PALETTE.blood);
  }

  private updateLock(dt: number): void {
    this.deadClickCooldown = Math.max(0, this.deadClickCooldown - dt);
    const now = this.engine.now();
    const jammed = this.attackGate.lockReason(now) === 'jam';
    this.bar.setJam(jammed ? this.attackGate.lockProgress(now) : 0);
    if (!jammed && this.player.tintTopLeft === MISS_TINT) this.player.clearTint();
  }

  private spawnWave(kind: WaveKind, damage: number, breaker: boolean): void {
    const p = this.player;
    const key = `wave-${kind}`;
    const w = this.waves.create(p.x + p.facing * 10, p.y - p.heightPx / 2, key) as Phaser.Physics.Arcade.Image;
    w.setDepth(35).setFlipX(p.facing < 0);
    const body = w.body as Phaser.Physics.Arcade.Body;
    body.setAllowGravity(false);
    body.setSize(w.width * 0.7, w.height * 0.8);
    const speed = COMBAT.waveSpeed * (kind === 'clean' ? 1 : COMBAT.waveSpeedOnBeatMul);
    body.setVelocityX(p.facing * speed);
    if (kind !== 'clean') w.setBlendMode(Phaser.BlendModes.ADD);
    const range = kind === 'charged' ? COMBAT.waveRangeCharged : kind === 'beat' ? COMBAT.waveRangeOnBeat : COMBAT.waveRangeClean;
    const life = range / speed;
    const data: WaveData = { kind, damage, breaker, life, hit: new Set() };
    w.setData('wave', data);
    w.setData('age', 0);
  }

  private updateWaves(dt: number): void {
    for (const obj of this.waves.getChildren()) {
      const w = obj as Phaser.Physics.Arcade.Image;
      const data = w.getData('wave') as WaveData;
      const age = (w.getData('age') as number) + dt;
      w.setData('age', age);
      const t = age / data.life;
      w.setAlpha(1 - t * t);
      w.setScale(1 + t * 0.4, 1 + t * 0.25);
      if (t >= 1) w.destroy();
    }
  }

  private killWave(w: Phaser.Physics.Arcade.Image, sparks: boolean): void {
    if (!w.active) return;
    if (sparks) this.sparks(w.x, w.y, PALETTE.steelLight, 4, 60);
    w.destroy();
  }

  private waveHitsDummy(w: Phaser.Physics.Arcade.Image, dummy: Phaser.Physics.Arcade.Sprite): void {
    const data = w.getData('wave') as WaveData | undefined;
    if (!data || data.hit.has(dummy)) return;
    data.hit.add(dummy);

    let hp = (dummy.getData('hp') as number) - data.damage;
    const big = data.kind !== 'clean';
    this.floatText(dummy.x, dummy.y - 28, `-${data.damage}`, big ? PALETTE.gold : PALETTE.steelLight, big ? 2 : 1);
    this.sparks(dummy.x, dummy.y - 16, big ? PALETTE.fire : PALETTE.steelLight, big ? 10 : 4, 90);
    this.tweens.add({
      targets: dummy,
      angle: { from: (w.body as Phaser.Physics.Arcade.Body).velocity.x > 0 ? 10 : -10, to: 0 },
      duration: 260,
      ease: 'Back.out',
    });
    dummy.setTintFill(0xffffff);
    this.time.delayedCall(60, () => dummy.clearTint());
    if (hp <= 0) {
      this.floatText(dummy.x, dummy.y - 40, 'WRECKED!', PALETTE.fire);
      hp = DUMMY_HP;
    }
    dummy.setData('hp', hp);
    if (data.kind === 'clean') this.killWave(w, false);
  }

  private waveHitsBarrier(w: Phaser.Physics.Arcade.Image, block: Phaser.Physics.Arcade.Image): void {
    const data = w.getData('wave') as WaveData | undefined;
    if (!data || !block.active) return;
    if (data.breaker) {
      this.shatterBarrier(block);
      return;
    }
    this.synth.playClink();
    this.sparks(w.x + (w.flipX ? -6 : 6), w.y, PALETTE.purpleLight, 5, 70);
    this.killWave(w, false);
    if (this.hintCooldown <= 0) {
      const msg = this.hasDistortion ? 'HOLD J, RELEASE ON-BEAT!' : 'TOO WEAK... NEED MORE GAIN';
      this.floatText(this.player.x, this.player.y - this.player.heightPx - 18, msg, PALETTE.purpleLight);
      this.hintCooldown = 2.5;
    }
  }

  private shatterBarrier(hitBlock: Phaser.Physics.Arcade.Image): void {
    // Shatter every cracked block of this barrier (same column cluster).
    const blocks = this.cracked.getChildren().filter((b) => Math.abs((b as Phaser.Physics.Arcade.Image).x - hitBlock.x) <= TILE * 2);
    for (const b of blocks) {
      const img = b as Phaser.Physics.Arcade.Image;
      for (let i = 0; i < 6; i++) {
        const s = this.add.image(img.x + Phaser.Math.Between(-6, 6), img.y + Phaser.Math.Between(-6, 6), 'shard').setDepth(40);
        this.tweens.add({
          targets: s,
          x: s.x + Phaser.Math.Between(10, 70),
          y: s.y + Phaser.Math.Between(-40, 30),
          angle: Phaser.Math.Between(-360, 360),
          alpha: 0,
          duration: Phaser.Math.Between(400, 800),
          ease: 'Quad.out',
          onComplete: () => s.destroy(),
        });
      }
      this.sparks(img.x, img.y, PALETTE.purpleLight, 6, 120);
      img.destroy();
    }
    this.barrierBroken = true;
    this.synth.playShatter();
    this.cameras.main.shake(350, 0.012);
    this.cameras.main.flash(120, 166, 91, 214);
    this.banner('BARRIER SHATTERED!', 'THE WAY FORWARD IS OPEN', PALETTE.purpleLight);
  }

  private collectPedal(): void {
    if (!this.pedal?.active || this.hasDistortion) return;
    this.hasDistortion = true;
    const { x, y } = this.pedal;
    this.pedal.destroy();
    this.synth.playPickup();
    this.sparks(x, y, PALETTE.fire, 24, 140);
    const ring = this.add.image(x, y, 'ring').setDepth(40).setTint(PALETTE.fire).setBlendMode(Phaser.BlendModes.ADD);
    this.tweens.add({ targets: ring, scale: 4, alpha: 0, duration: 500, onComplete: () => ring.destroy() });
    this.hud.setPedal(true);
    this.banner('DISTORTION PEDAL', 'HOLD J/X AND RELEASE ON THE BEAT TO SMASH BARRIERS', PALETTE.fire);
  }

  private finish(): void {
    this.finished = true;
    this.banner('VERTICAL SLICE CLEARED', `BEST COMBO X${this.groove.bestCombo}  -  PRESS R TO REPLAY`, PALETTE.gold, 6000);
  }

  // ------------------------------------------------------------------ fx helpers

  private judgementPopup(hit: HitResult, charged: boolean): void {
    const on = hit.judgement === 'ON_BEAT';
    const text = on ? (charged ? 'POWER CHORD!' : 'ON-BEAT!') : 'MISS!';
    // Only one judgement label above the hero at a time.
    this.judgeText?.destroy();
    this.judgeText = this.floatText(this.player.x, this.player.y - this.player.heightPx - 6, text, on ? (charged ? PALETTE.purpleLight : PALETTE.fire) : PALETTE.blood);
  }

  private floatText(x: number, y: number, text: string, tint: number, scale = 1): Phaser.GameObjects.BitmapText {
    const t = pixelText(this, Math.round(x), Math.round(y), text, tint).setOrigin(0.5).setDepth(60).setScale(scale);
    this.tweens.add({
      targets: t,
      y: y - 16,
      alpha: { from: 1, to: 0 },
      duration: 700,
      ease: 'Quad.out',
      onComplete: () => t.destroy(),
    });
    return t;
  }

  private sparks(x: number, y: number, tint: number, count: number, speed: number): void {
    for (let i = 0; i < count; i++) {
      const p = this.add.image(x, y, 'px').setTint(tint).setDepth(45);
      const a = Math.random() * Math.PI * 2;
      const v = speed * (0.4 + Math.random() * 0.6);
      this.tweens.add({
        targets: p,
        x: x + Math.cos(a) * v * 0.3,
        y: y + Math.sin(a) * v * 0.3,
        alpha: 0,
        duration: 250 + Math.random() * 250,
        onComplete: () => p.destroy(),
      });
    }
  }

  private dust(x: number, y: number, count: number): void {
    for (let i = 0; i < count; i++) {
      const p = this.add.image(x + Phaser.Math.Between(-5, 5), y - 1, 'px').setTint(PALETTE.steel).setDepth(29);
      this.tweens.add({ targets: p, x: p.x + Phaser.Math.Between(-12, 12), y: y - 5, alpha: 0, duration: 300, onComplete: () => p.destroy() });
    }
  }

  private banner(title: string, subtitle: string, tint: number, duration = 3200): void {
    const cy = Math.round(GAME_HEIGHT * 0.26);
    const band = pin(this.add.rectangle(GAME_WIDTH / 2, cy, GAME_WIDTH, 34, PALETTE.black, 0.85)).setDepth(90);
    const a = pin(pixelText(this, GAME_WIDTH / 2, cy - 7, title, tint).setOrigin(0.5).setScale(2)).setDepth(91);
    const b = pin(pixelText(this, GAME_WIDTH / 2, cy + 10, subtitle, PALETTE.chrome).setOrigin(0.5)).setDepth(91);
    // A new banner replaces the previous one.
    for (const old of this.bannerItems) {
      this.tweens.killTweensOf(old);
      old.destroy();
    }
    const items = [band, a, b];
    this.bannerItems = items;
    this.tweens.add({ targets: items, alpha: { from: 0, to: 1 }, duration: 200 });
    this.time.delayedCall(duration, () => {
      if (this.bannerItems !== items) return;
      this.tweens.add({ targets: items, alpha: 0, duration: 400, onComplete: () => items.forEach((i) => i.destroy()) });
    });
  }
}
