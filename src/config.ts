/** Global constants & tuning. Keep magic numbers here, not in scenes. */

/**
 * Visible area in world units (16:9). Smaller = camera closer to the action.
 * 320x180 world units x RENDER_SCALE 2 = base screen resolution 640x360 px.
 */
export const GAME_WIDTH = 320;
export const GAME_HEIGHT = 180;

/**
 * Integer render scale: the canvas is GAME_WIDTH*RENDER_SCALE wide and cameras zoom by it.
 * World art (16 px tiles) shows as RENDER_SCALE-sized blocks; the 64 px hero PNGs, drawn at
 * 1/RENDER_SCALE in world units, render 1:1 with full detail. Keep it an integer.
 */
export const RENDER_SCALE = 2;
/** Base screen resolution in real pixels (the canvas size): 640x360. */
export const SCREEN_WIDTH = GAME_WIDTH * RENDER_SCALE;
export const SCREEN_HEIGHT = GAME_HEIGHT * RENDER_SCALE;
export const TILE = 16;

/**
 * Parallax background layers, back to front. Engine-neutral data — the same values map 1:1
 * onto Godot 4 `Parallax2D` nodes:
 *   file        -> Sprite2D.texture ("res://assets/bg_layer/<file>")
 *   scrollFactor-> Parallax2D.scroll_scale = Vector2(scrollFactor, 0)  (0 = fixed, 1 = moves with the world)
 *   depth       -> Parallax2D.z_index (behind tiles/hero, which sit at depth >= 0)
 * Seamless horizontal looping = Parallax2D.repeat_size.x = texture width * scale.
 */
/**
 * World 1 platform tiles (built from the PixelLab sheet by tools/make_world1_tiles.py).
 * Loaded under the same keys as the procedural textures, which stay as the fallback.
 * * tiles: 160x16 = stone, top, stoneAlt, ceiling + 6 wall variants (see WALL_TILES in data/wallTiles.ts); cracked: 16x16.
 */
export const WORLD_TILES = {
  tiles: 'assets/world_1_assets/world1_tiles.png',
  cracked: 'assets/world_1_assets/world1_cracked.png',
} as const;

export const PARALLAX_LAYERS = [
  { key: 'bg_layer_1_sky', file: 'bg_layer_1_sky.png', scrollFactor: 0.1, depth: -40 },
  { key: 'bg_layer_2_far', file: 'bg_layer_2_far.png', scrollFactor: 0.25, depth: -25 },
  { key: 'bg_layer_3_near', file: 'bg_layer_3_near.png', scrollFactor: 0.75, depth: -10 },
] as const;
export type ParallaxLayerDef = (typeof PARALLAX_LAYERS)[number];
export const PARALLAX_DIR = 'assets/bg_layer/';

/** Placeholder palette for missing background layers (Blasphemous-like: void, rust, gold, blood). */
export const PARALLAX_PLACEHOLDER = {
  void: 0x0b090c,
  rust: 0x4d2018,
  gold: 0xb58f45,
  blood: 0x8c1424,
  /** Placeholder textures are drawn at 320x180 so they scale x2 to the 640x360 screen. */
  width: 320,
  height: 180,
} as const;

/** Dark metal palette: black, steel, purple, fire. */
export const PALETTE = {
  void: 0x07060a,
  black: 0x0b0a10,
  coal: 0x16141d,
  iron: 0x26232f,
  gunmetal: 0x3a3746,
  steel: 0x6e7383,
  steelLight: 0xa9afbd,
  chrome: 0xe3e7ef,
  purpleDark: 0x2e1446,
  purple: 0x6b2fa3,
  purpleLight: 0xa65bd6,
  fireDark: 0x8a1a12,
  fire: 0xff5a1f,
  fireLight: 0xffa53a,
  gold: 0xffd75a,
  blood: 0xb3202a,
  skin: 0xe0a982,
  skinShade: 0xa8704f,
  hair: 0x2a1f1a,
} as const;

/** Converts a 0xRRGGBB number into a CSS color string. */
export const css = (c: number): string => `#${c.toString(16).padStart(6, '0')}`;

export const WORLD1 = {
  name: 'FORGE OF STEEL',
  bpm: 120,
};

export const RHYTHM = {
  /**
   * Half-width of the ON-BEAT window in ms (±130 ms = 260 ms, about half a beat at 120 BPM).
   * Was ±90 ms, which felt too strict. Anti-mash rules (core/AttackGate) keep a wide window fair.
   */
  hitWindowMs: 130,
  beatsPerBar: 4,
  /** Extra user calibration offset (ms) added to the measured audio output latency. */
  audioOffsetMs: 0,
  /** Delay before the first beat, so the scheduler has time to warm up. */
  leadInSec: 0.6,
};

/**
 * Hero artwork (PNG files in public/assets): 64x64, character fills the full height.
 * Drawn at 1/RENDER_SCALE in world units = 64 px on screen, pixel-for-pixel (32 world units tall,
 * two tiles). `body` is the physics hitbox in world units (independent of the art).
 */
export const HERO_ART = {
  scale: 1 / RENDER_SCALE,
  body: { w: 12, h: 30 },
  /** Run animation playback speed (frames per second). */
  runFps: 13,
  /** Hitbox used with the procedural fallback sprite (16x24 frames). */
  fallbackBody: { w: 8, h: 21 },
};

/**
 * Camera follow. Horizontal lerp must stay 1: the camera scroll and the hero are rounded to whole
 * pixels independently, so a lagging (lerped) camera makes the running hero jitter back and forth
 * by a pixel every frame, which reads as a blurred run animation. Locked, the hero keeps a fixed
 * screen position while running. Vertical smoothing is fine (jumps are short).
 */
export const CAMERA = {
  lerpX: 1,
  lerpY: 0.12,
  offsetY: 20,
};

export const PLAYER = {
  maxSpeed: 150,
  accelGround: 1400,
  accelAir: 900,
  dragGround: 1600,
  dragAir: 300,
  jumpVelocity: 340,
  /** Velocity multiplier applied when jump is released early (variable jump height). */
  jumpCut: 0.45,
  gravity: 950,
  maxFall: 420,
  coyoteSec: 0.09,
  jumpBufferSec: 0.11,
  attackPoseSec: 0.16,
  /** How long the riff key must be held (with Distortion) before the charge is ready. */
  chargeSec: 0.32,
};

export const COMBAT = {
  baseDamage: 5,
  /** ON-BEAT riff damage = baseDamage * this. */
  onBeatMultiplier: 3,
  chargedOnBeatDamage: 25,
  chargedOffBeatDamage: 6,
  waveSpeed: 280,
  /** Wave travel distance (world units) — an ON-BEAT riff reaches about twice as far. */
  waveRangeClean: 56,
  waveRangeOnBeat: 120,
  waveRangeCharged: 160,
  /** ON-BEAT and charged waves also fly faster. */
  waveSpeedOnBeatMul: 1.25,
  /**
   * Anti-mash: an OFF-BEAT attack jams the guitar for this long (no attacks).
   * After an ON-BEAT attack the next one unlocks when the next beat's hit window opens
   * (one attack per beat; ~0.32-0.5 s at 120 BPM). See core/AttackGate.ts.
   */
  offBeatJamSec: 0.7,
};

export const GAIN = {
  max: 100,
  perOnBeat: 10,
  perComboStep: 2,
  maxComboBonus: 10,
  chargedBonus: 15,
  decayPerSec: 3,
};

export const KNIGHT = {
  hp: 30,
  /** Pixels moved per kick-drum hit while patrolling / while closing in on the player. */
  stepPx: 8,
  chaseStepPx: 12,
  aggroRange: 120,
  strikeRange: 42,
  /** Wind-up is followed by this many slashes (2 = double slash if the player stays in range). */
  strikesPerWindup: 2,
  staggerKicks: 4,
  /** Max patrol distance from the spawn point, in tiles. */
  patrolTiles: 6,
  /** Strike hitbox reach in front of the knight (px) and how long it stays active (s). */
  strikeReach: 32,
  strikeActiveSec: 0.15,
  gainReward: 30,
  /** Damage dealt to the player: touching the knight / its sword strike. */
  contactDamage: 10,
  strikeDamage: 25,
};

export const CRAWLER = {
  hp: 10,
  /** One hop per snare hit (beats 2 and 4). */
  hopPx: 16,
  aggroRange: 96,
  /** Max patrol distance from the spawn point, in tiles. */
  patrolTiles: 3,
  contactDamage: 10,
  gainReward: 10,
};

export const PLAYER_HEALTH = {
  max: 100,
  /** Below this ratio the HP bar pulses as a warning. */
  lowRatio: 0.3,
  /** Time between dying and respawning at the room's spawn point. */
  respawnDelaySec: 1.6,
  /** Grace period after respawning. */
  respawnInvulnSec: 1.5,
};

export const HURT = {
  knockbackX: 200,
  knockbackY: 170,
  stunSec: 0.25,
  invulnSec: 0.9,
  gainLoss: 20,
};
