/**
 * Procedural pixel-art textures (placeholders until real art exists).
 * Everything is painted pixel-by-pixel into canvas textures — no image files.
 */
import Phaser from 'phaser';
import { PALETTE, TILE, WORLD_TILES, css } from '../config';

type PixelMap = string[];
type ColorKey = Record<string, number>;

const SPRITE_COLORS: ColorKey = {
  K: PALETTE.black,
  D: PALETTE.coal,
  d: PALETTE.iron,
  S: PALETTE.steel,
  L: PALETTE.steelLight,
  W: PALETTE.chrome,
  P: PALETTE.purple,
  Q: PALETTE.purpleLight,
  F: PALETTE.fire,
  f: PALETTE.fireLight,
  Y: PALETTE.gold,
  R: PALETTE.blood,
  C: PALETTE.skin,
  c: PALETTE.skinShade,
  H: PALETTE.hair,
};

function paint(ctx: CanvasRenderingContext2D, map: PixelMap, ox = 0, oy = 0, colors = SPRITE_COLORS): void {
  map.forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      const c = colors[row[x]];
      if (c === undefined) continue;
      ctx.fillStyle = css(c);
      ctx.fillRect(ox + x, oy + y, 1, 1);
    }
  });
}

function px(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, color: number): void {
  ctx.fillStyle = css(color);
  ctx.fillRect(x, y, w, h);
}

function canvasTexture(
  scene: Phaser.Scene,
  key: string,
  w: number,
  h: number,
  draw: (ctx: CanvasRenderingContext2D) => void,
): Phaser.Textures.CanvasTexture {
  if (scene.textures.exists(key)) scene.textures.remove(key);
  const tex = scene.textures.createCanvas(key, w, h);
  if (!tex) throw new Error(`Cannot create texture ${key}`);
  const ctx = tex.getContext();
  ctx.imageSmoothingEnabled = false;
  draw(ctx);
  tex.refresh();
  return tex;
}

/** Deterministic PRNG so the generated art is stable between runs. */
function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

// ------------------------------------------------------------------ hero

const HERO_UPPER: PixelMap = [
  '................',
  '.....KKKKK......',
  '....KHHHHHK.....',
  '...KHHHHHHHK....',
  '...KHHHCCCCK....',
  '..KHHHCCKCCK....',
  '..KHHHCCCCcK....',
  '..KHHHKcCCK.....',
  '..KHHKDDKK......',
  '..KHKDDSDDK.....',
  '...KDDDSDDDK....',
  '...KDDDDDCCK..LK',
  '..KPPPPDDKKKLLK.',
  '.KPQQPPPPLLLK...',
  '.KPQPPPPPKK.....',
  '..KPPPPPK.......',
];

const HERO_UPPER_ATTACK: PixelMap = [
  ...HERO_UPPER.slice(0, 11),
  '...KDDDDDDCCK...',
  '..KPPPPPDKLLLLWK',
  '.KPQQPPPPK......',
  '.KPQPPPPK.......',
  '..KPPPPK........',
];

const LEGS_IDLE: PixelMap = [
  '...KDDDDDK......',
  '...KDDKDDK......',
  '...KDDKDDK......',
  '...KDDKDDK......',
  '...KDdKDdK......',
  '...KSSKSSK......',
  '..KSLSKSLSK.....',
  '..KKKKKKKKK.....',
];

const LEGS_RUN_A: PixelMap = [
  '...KDDDDDK......',
  '..KDDDKDDK......',
  '..KDDK.KDDK.....',
  '.KDDK...KDDK....',
  '.KDdK....KDdK...',
  'KSSK.....KSSK...',
  'KSLSK....KSLSK..',
  'KKKK......KKKK..',
];

const LEGS_RUN_B: PixelMap = [
  '...KDDDDDK......',
  '...KDDDDK.......',
  '....KDDDK.......',
  '....KDDK........',
  '....KDdDK.......',
  '....KSSSK.......',
  '....KSLSSK......',
  '....KKKKKK......',
];

const LEGS_JUMP: PixelMap = [
  '...KDDDDDK......',
  '..KDDDDDDDK.....',
  '..KDDK.KDDK.....',
  '..KSSK..KDDK....',
  '..KSLSK.KSSK....',
  '..KKKK..KSLSK...',
  '........KKKK....',
  '................',
];

export const HERO_FRAMES = ['idle0', 'idle1', 'run0', 'run1', 'run2', 'run3', 'jump', 'fall', 'attack'] as const;
export type HeroFrame = (typeof HERO_FRAMES)[number];

function heroSheet(scene: Phaser.Scene): void {
  const W = 16;
  const H = 24;
  const tex = canvasTexture(scene, 'hero', W * HERO_FRAMES.length, H, (ctx) => {
    const frame = (i: number, upper: PixelMap, legs: PixelMap, upperDy = 0) => {
      paint(ctx, legs, i * W, 16);
      paint(ctx, upper, i * W, upperDy);
    };
    frame(0, HERO_UPPER, LEGS_IDLE);
    frame(1, HERO_UPPER, LEGS_IDLE, 1);
    frame(2, HERO_UPPER, LEGS_RUN_A);
    frame(3, HERO_UPPER, LEGS_RUN_B, -1);
    frame(4, HERO_UPPER, mirrorLegs(LEGS_RUN_A));
    frame(5, HERO_UPPER, LEGS_RUN_B, -1);
    frame(6, HERO_UPPER, LEGS_JUMP);
    frame(7, HERO_UPPER, LEGS_IDLE, -1);
    frame(8, HERO_UPPER_ATTACK, LEGS_IDLE);
  });
  HERO_FRAMES.forEach((name, i) => tex.add(name, 0, i * W, 0, W, H));
}

/** Swaps which leg is in front for the second half of the run cycle. */
function mirrorLegs(map: PixelMap): PixelMap {
  return map.map((row) => {
    const body = row.slice(0, 13).split('').reverse().join('');
    return body + row.slice(13);
  });
}

// ------------------------------------------------------------------ tiles

/** Tileset indices of the procedural fallback sheet (the World 1 sheet adds wall variants: data/wallTiles.ts). */
export const TILES = { stone: 0, top: 1, stoneAlt: 2, ceiling: 3 } as const;

function brick(ctx: CanvasRenderingContext2D, ox: number, seed: number, alt: boolean): void {
  const r = rng(seed);
  px(ctx, ox, 0, TILE, TILE, PALETTE.coal);
  // Two rows of offset bricks.
  for (let row = 0; row < 2; row++) {
    const y = row * 8;
    px(ctx, ox, y + 7, TILE, 1, PALETTE.black); // mortar
    const shift = row === 0 ? 0 : 8;
    for (const bx of [shift, shift + 8]) {
      const x = ox + (bx % 16);
      px(ctx, x, y, 1, 7, PALETTE.black);
      px(ctx, x + 1, y, 6, 1, PALETTE.iron); // top highlight
      px(ctx, x + 1, y + 1, 1, 5, PALETTE.iron);
      // speckles
      for (let i = 0; i < 3; i++) {
        px(ctx, x + 2 + Math.floor(r() * 5), y + 2 + Math.floor(r() * 4), 1, 1, r() > 0.5 ? PALETTE.black : PALETTE.iron);
      }
    }
  }
  if (alt) {
    // embedded steel rivet plate
    px(ctx, ox + 4, 3, 8, 9, PALETTE.gunmetal);
    px(ctx, ox + 4, 3, 8, 1, PALETTE.steel);
    px(ctx, ox + 5, 4, 1, 1, PALETTE.steelLight);
    px(ctx, ox + 10, 4, 1, 1, PALETTE.steelLight);
    px(ctx, ox + 5, 10, 1, 1, PALETTE.steelLight);
    px(ctx, ox + 10, 10, 1, 1, PALETTE.steelLight);
    px(ctx, ox + 4, 11, 8, 1, PALETTE.black);
  }
}

/** Queue the World 1 tile PNGs in a preload(). If a file is missing, tileset() draws the procedural one. */
export function preloadWorldTiles(scene: Phaser.Scene): void {
  scene.load.on(Phaser.Loader.Events.FILE_LOAD_ERROR, (file: Phaser.Loader.File) => {
    if (file.key in WORLD_TILES) console.warn(`[tiles] Could not load ${file.src} — using procedural tiles.`);
  });
  for (const [key, url] of Object.entries(WORLD_TILES)) scene.load.image(key, url);
}

function tileset(scene: Phaser.Scene): void {
  // PNG tiles from preloadWorldTiles() win; the procedural ones are only drawn when they are missing.
  if (!scene.textures.exists('tiles')) canvasTexture(scene, 'tiles', TILE * 4, TILE, (ctx) => {
    brick(ctx, 0, 7, false);
    // top: brick + steel plate surface with rivets
    brick(ctx, TILE, 11, false);
    px(ctx, TILE, 0, TILE, 4, PALETTE.gunmetal);
    px(ctx, TILE, 0, TILE, 1, PALETTE.steelLight);
    px(ctx, TILE, 1, TILE, 1, PALETTE.steel);
    px(ctx, TILE, 4, TILE, 1, PALETTE.black);
    px(ctx, TILE + 2, 2, 1, 1, PALETTE.chrome);
    px(ctx, TILE + 13, 2, 1, 1, PALETTE.chrome);
    brick(ctx, TILE * 2, 23, true);
    // ceiling: brick with dripping darker bottom edge
    brick(ctx, TILE * 3, 31, false);
    px(ctx, TILE * 3, 14, TILE, 2, PALETTE.black);
    px(ctx, TILE * 3 + 3, 13, 2, 1, PALETTE.black);
    px(ctx, TILE * 3 + 10, 12, 1, 2, PALETTE.black);
  });

  // Cracked acoustic barrier: brick + glowing fractures.
  if (!scene.textures.exists('cracked')) canvasTexture(scene, 'cracked', TILE, TILE, (ctx) => {
    brick(ctx, 0, 99, false);
    px(ctx, 0, 0, TILE, TILE, PALETTE.iron);
    px(ctx, 0, 0, TILE, 1, PALETTE.gunmetal);
    px(ctx, 0, 0, 1, TILE, PALETTE.gunmetal);
    px(ctx, 15, 0, 1, TILE, PALETTE.black);
    px(ctx, 0, 15, TILE, 1, PALETTE.black);
    const crack: [number, number][] = [
      [8, 0], [8, 1], [7, 2], [7, 3], [6, 4], [7, 5], [8, 6], [9, 7], [9, 8], [8, 9],
      [7, 10], [7, 11], [8, 12], [9, 13], [9, 14], [10, 15],
      [6, 4], [5, 5], [4, 5], [3, 6], [2, 6], [1, 7],
      [9, 8], [10, 8], [11, 9], [12, 9], [13, 10], [14, 10],
    ];
    for (const [x, y] of crack) {
      px(ctx, x, y, 1, 1, PALETTE.black);
      px(ctx, x + 1, y, 1, 1, PALETTE.purpleLight);
    }
    px(ctx, 9, 7, 1, 1, PALETTE.fireLight);
    px(ctx, 8, 12, 1, 1, PALETTE.fire);
  });
}

// ------------------------------------------------------------------ props

function props(scene: Phaser.Scene): void {
  // Amp stack (32x32): steel-framed cab with four speakers.
  canvasTexture(scene, 'amp', 32, 32, (ctx) => {
    px(ctx, 0, 0, 32, 32, PALETTE.black);
    px(ctx, 1, 1, 30, 30, PALETTE.coal);
    px(ctx, 1, 1, 30, 5, PALETTE.iron);
    px(ctx, 3, 2, 12, 3, PALETTE.gold); // logo plate
    px(ctx, 4, 3, 10, 1, PALETTE.fireDark);
    for (let k = 0; k < 4; k++) px(ctx, 20 + k * 3, 3, 2, 2, PALETTE.steelLight); // knobs
    px(ctx, 1, 6, 30, 1, PALETTE.black);
    const cone = (cx: number, cy: number) => {
      for (let y = -6; y <= 6; y++) {
        for (let x = -6; x <= 6; x++) {
          const d = Math.sqrt(x * x + y * y);
          if (d <= 6.3) px(ctx, cx + x, cy + y, 1, 1, d > 5.3 ? PALETTE.gunmetal : d > 2.5 ? PALETTE.iron : PALETTE.purpleDark);
        }
      }
      px(ctx, cx - 1, cy - 1, 2, 2, PALETTE.steel);
    };
    cone(9, 13);
    cone(23, 13);
    cone(9, 25);
    cone(23, 25);
  });

  // Torch flame (8x12) — scaled on the beat.
  canvasTexture(scene, 'flame', 8, 12, (ctx) => {
    paint(ctx, [
      '...f....',
      '...ff...',
      '..fYf...',
      '..fYff..',
      '.fYYYf..',
      '.FfYYfF.',
      'FFfYYfFF',
      'FFffffFF',
      '.FFFFFF.',
      '.RFFFFR.',
      '..RRRR..',
      '...RR...',
    ]);
  });
  canvasTexture(scene, 'sconce', 8, 8, (ctx) => {
    paint(ctx, ['KSSSSSSK', '.KLSSLK.', '..KSSK..', '..KSSK..', '...KK...', '...SK...', '...SK...', '..KSSK..']);
  });

  // Distortion pedal (14x14).
  canvasTexture(scene, 'pedal', 14, 14, (ctx) => {
    paint(ctx, [
      '..KKKKKKKKKK..',
      '.KFFFFFFFFFFK.',
      '.KFWKFFFFKWFK.',
      '.KFKKFFFFKKFK.',
      '.KFFFFRRFFFFK.',
      '.KFfYYYYYYfFK.',
      '.KFfYKKKKYfFK.',
      '.KFfYYYYYYfFK.',
      '.KFFFFFFFFFFK.',
      '.KFFFKLLKFFFK.',
      '.KFFKWLLWKFFK.',
      '.KFFFKKKKFFFK.',
      '.KRRRRRRRRRRK.',
      '..KKKKKKKKKK..',
    ]);
  });
  canvasTexture(scene, 'pedestal', 20, 10, (ctx) => {
    paint(
      ctx,
      [
        'KKKKKKKKKKKKKKKKKKKK',
        'KLLLLLLLLLLLLLLLLLLK',
        'KSSSSSSSSSSSSSSSSSSK',
        '.KddddddddddddddddK.',
        '..KdddPPPPPPPPdddK..',
        '..KddddddddddddddK..',
        '..KddddddddddddddK..',
        '.KSSSSSSSSSSSSSSSSK.',
        'KLLLLLLLLLLLLLLLLLLK',
        'KKKKKKKKKKKKKKKKKKKK',
      ],
      0,
      0,
    );
  });

  // Training dummy: a battered speaker cab on a pole (16x24).
  canvasTexture(scene, 'dummy', 16, 24, (ctx) => {
    paint(ctx, [
      '..KKKKKKKKKKKK..',
      '.KddddddddddddK.',
      '.KdKKKdddKKKddK.',
      '.KdKRKdddKRKddK.',
      '.KdKKKdddKKKddK.',
      '.KddddddddddddK.',
      '.KdddKKKKKKdddK.',
      '.KddKSKSKSKKddK.',
      '.KddddddddddddK.',
      '..KKKKKKKKKKKK..',
      '......KSSK......',
      '......KSSK......',
      '....KKSLLSKK....',
      '...KSSSSSSSSK...',
      '......KSSK......',
      '......KSSK......',
      '......KSSK......',
      '......KSSK......',
      '......KSSK......',
      '......KSSK......',
      '....KKKSSKKK....',
      '...KSSSSSSSSK...',
      '..KLLLLLLLLLLK..',
      '..KKKKKKKKKKKK..',
    ]);
  });

  // Exit gate (32x48).
  canvasTexture(scene, 'gate', 32, 48, (ctx) => {
    px(ctx, 0, 8, 32, 40, PALETTE.black);
    for (let y = 0; y < 10; y++) {
      const half = Math.round(Math.sqrt(Math.max(0, 100 - (10 - y) * (10 - y))) * 1.6);
      px(ctx, 16 - half, y, half * 2, 1, PALETTE.black);
    }
    // inner purple glow
    for (let y = 4; y < 48; y++) {
      const inset = y < 12 ? 12 - y + 3 : 3;
      const c = y < 20 ? PALETTE.purpleLight : y < 34 ? PALETTE.purple : PALETTE.purpleDark;
      px(ctx, inset, y, 32 - inset * 2, 1, c);
    }
    // bars
    for (let x = 6; x < 28; x += 5) px(ctx, x, 6, 1, 42, PALETTE.steel);
    px(ctx, 3, 22, 26, 1, PALETTE.steelLight);
    px(ctx, 3, 36, 26, 1, PALETTE.steelLight);
  });
}

// ------------------------------------------------------------------ fx

/** Pixel crescent pointing right: the sound wave of a riff. */
function crescent(
  scene: Phaser.Scene,
  key: string,
  w: number,
  h: number,
  outer: number,
  inner: number,
  edge: number,
  core: number,
): void {
  canvasTexture(scene, key, w, h, (ctx) => {
    const cy = (h - 1) / 2;
    const r = h / 2;
    const cx = w - r - 1;
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const d = Math.hypot(x - cx, (y - cy) * 1.0);
        const d2 = Math.hypot(x - (cx - r * 0.45), y - cy);
        if (d <= r && d2 > r * 0.92) {
          const rim = d > r - 1.5;
          const mid = d > r - r * 0.35;
          px(ctx, x, y, 1, 1, rim ? edge : mid ? inner : outer);
        }
      }
    }
    // hot core line
    px(ctx, Math.round(cx + r * 0.55), Math.round(cy - r * 0.35), 1, Math.round(r * 0.7), core);
  });
}

function fx(scene: Phaser.Scene): void {
  crescent(scene, 'wave-clean', 12, 22, PALETTE.steel, PALETTE.steelLight, PALETTE.chrome, PALETTE.chrome);
  crescent(scene, 'wave-beat', 18, 32, PALETTE.fireDark, PALETTE.fire, PALETTE.gold, 0xffffff);
  crescent(scene, 'wave-charged', 26, 46, PALETTE.purple, PALETTE.purpleLight, PALETTE.fireLight, 0xffffff);
  canvasTexture(scene, 'px', 2, 2, (ctx) => px(ctx, 0, 0, 2, 2, 0xffffff));
  canvasTexture(scene, 'shard', 4, 4, (ctx) => {
    px(ctx, 0, 0, 4, 4, PALETTE.iron);
    px(ctx, 0, 0, 3, 1, PALETTE.gunmetal);
    px(ctx, 3, 1, 1, 3, PALETTE.black);
  });
  canvasTexture(scene, 'ring', 24, 24, (ctx) => {
    for (let y = 0; y < 24; y++)
      for (let x = 0; x < 24; x++) {
        const d = Math.hypot(x - 11.5, y - 11.5);
        if (d <= 11.5 && d >= 9.5) px(ctx, x, y, 1, 1, 0xffffff);
      }
  });
}

// ------------------------------------------------------------------ metronome knight

export const KNIGHT_FRAMES = ['idle', 'step', 'windup', 'strike', 'stagger'] as const;
export type KnightFrame = (typeof KNIGHT_FRAMES)[number];
/** Frame size and the x of the body's centre inside the frame (frames are wider for the sword). */
export const KNIGHT_FRAME = { w: 32, h: 28, bodyX: 12 } as const;

type Part = [x: number, y: number, w: number, h: number, color: number];

function knightParts(pose: KnightFrame): Part[] {
  const P = PALETTE;
  const sag = pose === 'stagger' ? 1 : 0;
  const parts: Part[] = [];
  // legs + boots
  if (pose === 'step' || pose === 'strike') {
    parts.push([6, 21, 4, 5, P.steel], [15, 21, 4, 5, P.steel], [5, 26, 5, 2, P.gunmetal], [15, 26, 5, 2, P.gunmetal]);
  } else {
    parts.push([8, 21, 4, 5, P.steel], [13, 21, 4, 5, P.steel], [7, 26, 5, 2, P.gunmetal], [13, 26, 5, 2, P.gunmetal]);
  }
  // torso, tabard, belt
  parts.push([7, 12 + sag, 11, 9 - sag, P.steel]);
  parts.push([10, 13 + sag, 5, 8 - sag, P.purple], [12, 13 + sag, 1, 8 - sag, P.purpleLight]);
  parts.push([7, 18, 11, 1, P.black], [12, 18, 1, 1, P.gold]);
  // pauldrons
  parts.push([5, 11 + sag, 4, 3, P.steelLight], [16, 11 + sag, 4, 3, P.steelLight]);
  // metronome-pyramid helmet
  for (let y = 1; y <= 10; y++) {
    const half = Math.floor((y - 1) * 0.5) + 1;
    parts.push([12 - half, y + sag * 2, half * 2 + 1, 1, P.steel]);
  }
  parts.push([9, 7 + sag * 2, 8, 1, P.black], [15, 7 + sag * 2, 1, 1, P.fire], [14, 7 + sag * 2, 1, 1, P.fireLight]);
  // arm + sword per pose
  switch (pose) {
    case 'idle':
    case 'step':
      parts.push([17, 13, 3, 4, P.steel], [20, 3, 2, 12, P.chrome], [18, 15, 6, 1, P.gold], [20, 16, 2, 3, P.coal]);
      break;
    case 'windup':
      parts.push([16, 6, 3, 7, P.steel], [1, 3, 16, 2, P.chrome], [17, 1, 1, 6, P.gold], [18, 3, 3, 2, P.coal]);
      break;
    case 'strike':
      parts.push([17, 14, 5, 2, P.steel], [22, 11, 1, 8, P.gold], [23, 14, 8, 2, P.chrome], [31, 15, 1, 1, P.chrome]);
      break;
    case 'stagger':
      parts.push([17, 15, 3, 4, P.steel], [20, 18, 2, 9, P.chrome], [18, 17, 6, 1, P.gold]);
      break;
  }
  return parts;
}

function knightSheet(scene: Phaser.Scene): void {
  const { w, h } = KNIGHT_FRAME;
  const tex = canvasTexture(scene, 'knight', w * KNIGHT_FRAMES.length, h, (ctx) => {
    KNIGHT_FRAMES.forEach((pose, i) => {
      const parts = knightParts(pose);
      // Pass 1: 1px black outline around every part; pass 2: fills.
      for (const [x, y, pw, ph] of parts) px(ctx, i * w + x - 1, y - 1, pw + 2, ph + 2, PALETTE.black);
      for (const [x, y, pw, ph, c] of parts) px(ctx, i * w + x, y, pw, ph, c);
      // helmet highlight on the left edge
      for (let y = 2; y <= 10; y++) {
        const half = Math.floor((y - 1) * 0.5) + 1;
        px(ctx, i * w + 12 - half, y + (pose === 'stagger' ? 2 : 0), 1, 1, PALETTE.steelLight);
      }
    });
  });
  KNIGHT_FRAMES.forEach((name, i) => tex.add(name, 0, i * w, 0, w, h));

  // Kite shield with a metronome emblem.
  canvasTexture(scene, 'knight-shield', 9, 16, (ctx) => {
    paint(ctx, [
      'KKKKKKKKK',
      'KLLLLLLSK',
      'KLSSQSSdK',
      'KLSSQSSdK',
      'KLSQQQSdK',
      'KLSQYQSdK',
      'KLSQQQSdK',
      'KLSSSSSdK',
      'KLSPPPSdK',
      '.KSSSSSdK',
      '.KLSSSdK.',
      '..KSSSdK.',
      '..KLSdK..',
      '...KSK...',
      '...KdK...',
      '....K....',
    ]);
  });

  // The metronome rod on top of the helmet (pivot at the bottom).
  canvasTexture(scene, 'pendulum', 3, 12, (ctx) => {
    px(ctx, 1, 0, 1, 12, PALETTE.chrome);
    px(ctx, 0, 3, 3, 3, PALETTE.gold);
    px(ctx, 0, 5, 3, 1, PALETTE.fireDark);
  });
}

// ------------------------------------------------------------------ snare crawler

export const CRAWLER_FRAMES = ['idle', 'hop'] as const;
export const CRAWLER_FRAME = { w: 16, h: 12 } as const;

/** A snare-drum shell on spider legs with one ember eye. Faces right; flipX for left. */
function crawlerSheet(scene: Phaser.Scene): void {
  const { w, h } = CRAWLER_FRAME;
  const body = [
    '....KKKKKKKK....',
    '...KLWWWWWWLK...',
    '..KSLLLLLLLLSK..',
    '..KRRPRRPRRfFK..',
    '..KRPRRPRRPRfK..',
    '..KdSSSSSSSSdK..',
    '...KKKKKKKKKK...',
  ];
  const legs: Record<(typeof CRAWLER_FRAMES)[number], string[]> = {
    idle: [
      '..KdK.KdK.KdK.K.',
      '.KdK..KdK..KdK..',
      '.KK...KK....KK..',
      '................',
      '................',
    ],
    hop: [
      '...KdKdKKdKdK...',
      '..KdK......KdK..',
      '..K..........K..',
      '................',
      '................',
    ],
  };
  const tex = canvasTexture(scene, 'crawler', w * CRAWLER_FRAMES.length, h, (ctx) => {
    CRAWLER_FRAMES.forEach((f, i) => {
      // idle: body low on planted legs (feet on the bottom row); hop: body raised, legs tucked
      const bodyY = f === 'hop' ? 0 : 2;
      paint(ctx, legs[f], i * w, bodyY + 7);
      paint(ctx, body, i * w, bodyY);
    });
  });
  CRAWLER_FRAMES.forEach((name, i) => tex.add(name, 0, i * w, 0, w, h));
}

/** Generates every placeholder texture. Call once from BootScene. */
export function generateTextures(scene: Phaser.Scene): void {
  heroSheet(scene);
  knightSheet(scene);
  crawlerSheet(scene);
  tileset(scene);
  props(scene);
  fx(scene);
}
