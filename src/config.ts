/** Global constants & tuning. Keep magic numbers here, not in scenes. */

/**
 * Internal resolution (16:9). Smaller = camera closer to the action. Change the zoom by changing
 * this, never with camera zoom: one game pixel must stay one canvas pixel to keep pixel art crisp.
 * 384x216 is 1.25x closer than the original 480x270.
 */
export const GAME_WIDTH = 384;
export const GAME_HEIGHT = 216;
export const TILE = 16;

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
  /** Half-width of the ON-BEAT window in ms. */
  hitWindowMs: 90,
  beatsPerBar: 4,
  /** Extra user calibration offset (ms) added to the measured audio output latency. */
  audioOffsetMs: 0,
  /** Delay before the first beat, so the scheduler has time to warm up. */
  leadInSec: 0.6,
};

/**
 * Hero artwork (PNG files in public/assets). The PNGs are 64x64 with the character filling the
 * full height; the rooms are built around a ~24-32 px hero, so they are drawn at half size.
 * `body` is the physics hitbox in world pixels (independent of the art).
 */
export const HERO_ART = {
  scale: 0.5,
  body: { w: 12, h: 30 },
  /** Hitbox used with the procedural fallback sprite (16x24 frames). */
  fallbackBody: { w: 8, h: 21 },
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
  onBeatMultiplier: 2,
  chargedOnBeatDamage: 25,
  chargedOffBeatDamage: 6,
  waveSpeed: 280,
  waveLifeClean: 0.22,
  waveLifeOnBeat: 0.32,
  waveLifeCharged: 0.45,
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
  /** Pixels moved per kick-drum hit. */
  stepPx: 8,
  aggroRange: 110,
  strikeRange: 34,
  staggerKicks: 4,
  /** Max patrol distance from the spawn point, in tiles. */
  patrolTiles: 6,
  /** Strike hitbox reach in front of the knight (px) and how long it stays active (s). */
  strikeReach: 28,
  strikeActiveSec: 0.15,
  gainReward: 30,
};

export const HURT = {
  knockbackX: 200,
  knockbackY: 170,
  stunSec: 0.25,
  invulnSec: 0.9,
  gainLoss: 20,
};
