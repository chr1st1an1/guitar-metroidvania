/**
 * Hero artwork from public/assets:
 *  - single poses: hero_idle.png, hero_run.png, hero_jump.png, hero_attack.png
 *  - run animation: every PNG in the run-frames folder (listed at build time by the
 *    `virtual:hero-assets` Vite plugin), played in name order as a loop
 *
 * Any missing file falls back along a chain per pose, ending in the procedural sprite
 * sheet from Textures.ts, so the game always has a hero to draw.
 */
import Phaser from 'phaser';
import heroAssets from 'virtual:hero-assets';
import { HERO_ART } from '../config';
import type { HeroFrame } from './Textures';

export type HeroPose = 'idle' | 'run' | 'jump' | 'attack';

/** Texture key and file for every single-image pose. */
export const HERO_PNG: Record<HeroPose, { key: string; url: string }> = {
  idle: { key: 'hero_idle', url: 'assets/hero_idle.png' },
  run: { key: 'hero_run', url: 'assets/hero_run.png' },
  jump: { key: 'hero_jump', url: 'assets/hero_jump.png' },
  attack: { key: 'hero_attack', url: 'assets/hero_attack.png' },
};

export const HERO_RUN_ANIM = 'hero-run';
const runFrameKey = (i: number) => `hero_run_f${i}`;
const runFrameUrls = heroAssets.runFrames;
/** Only request single poses whose file exists (avoids 404 noise for optional poses like hero_jump). */
const presentPoses = Object.values(HERO_PNG).filter((p) => heroAssets.poses.includes(p.url));

export interface HeroLook {
  /** Texture key (for an animation: the key of its first frame). */
  key: string;
  /** Frame of a sprite sheet (procedural fallback only). */
  frame?: string;
  /** Animation to play instead of a still texture. */
  anim?: string;
  /** Display scale for this art. */
  scale: number;
  /** Physics hitbox in world units. */
  body: { w: number; h: number };
  /** Row just below the feet, in source pixels (art may have transparent margin under the feet). */
  footY: number;
}

/** Bottom of the opaque pixels per texture key (or animation key), measured once at boot. */
const footLines = new Map<string, number>();

/** Queue all hero PNGs in a scene's preload(). Missing files are reported, not fatal. */
export function preloadHeroSprites(scene: Phaser.Scene): void {
  const ours = new Set<string>([...presentPoses.map((p) => p.key), ...runFrameUrls.map((_, i) => runFrameKey(i))]);
  scene.load.on(Phaser.Loader.Events.FILE_LOAD_ERROR, (file: Phaser.Loader.File) => {
    if (ours.has(file.key)) console.warn(`[hero] Could not load ${file.src} — using fallback art.`);
  });
  for (const { key, url } of presentPoses) scene.load.image(key, url);
  runFrameUrls.forEach((url, i) => scene.load.image(runFrameKey(i), url));
}

/**
 * After loading: crisp NEAREST filtering, foot-line measurement and the run animation
 * (built from whichever frames actually loaded, in name order).
 */
export function configureHeroSprites(scene: Phaser.Scene): void {
  const loaded = (key: string) => hasPng(scene, key);
  for (const { key } of Object.values(HERO_PNG)) if (loaded(key)) prepare(scene, key);

  const frames = runFrameUrls.map((_, i) => runFrameKey(i)).filter(loaded);
  if (frames.length && !scene.anims.exists(HERO_RUN_ANIM)) {
    // One shared foot line for the whole cycle keeps the natural up/down bob of the frames.
    footLines.set(HERO_RUN_ANIM, Math.max(...frames.map((k) => prepare(scene, k))));
    scene.anims.create({
      key: HERO_RUN_ANIM,
      frames: frames.map((key) => ({ key })),
      frameRate: HERO_ART.runFps,
      repeat: -1,
    });
  }
  if (runFrameUrls.length && frames.length < runFrameUrls.length) {
    console.warn(`[hero] Run animation: ${frames.length}/${runFrameUrls.length} frames loaded.`);
  }
}

function hasPng(scene: Phaser.Scene, key: string): boolean {
  // A failed load leaves no texture (or Phaser's '__MISSING' placeholder).
  return scene.textures.exists(key) && scene.textures.get(key).key !== '__MISSING';
}

/** Sets NEAREST filtering and returns (and caches) the texture's foot line. */
function prepare(scene: Phaser.Scene, key: string): number {
  const tex = scene.textures.get(key);
  tex.setFilter(Phaser.Textures.FilterMode.NEAREST);
  const cached = footLines.get(key);
  if (cached !== undefined) return cached;
  const img = tex.getSourceImage() as CanvasImageSource & { width: number; height: number };
  let foot = img.height;
  try {
    const c = document.createElement('canvas');
    c.width = img.width;
    c.height = img.height;
    const ctx = c.getContext('2d', { willReadFrequently: true });
    if (ctx) {
      ctx.drawImage(img, 0, 0);
      const { data } = ctx.getImageData(0, 0, img.width, img.height);
      foot = 0;
      for (let y = img.height - 1; y >= 0 && foot === 0; y--) {
        for (let x = 0; x < img.width; x++) {
          if (data[(y * img.width + x) * 4 + 3] > 16) {
            foot = y + 1;
            break;
          }
        }
      }
      if (foot === 0) foot = img.height; // fully transparent image: use the bottom edge
    }
  } catch {
    // Canvas unreadable: assume the feet touch the bottom edge.
  }
  footLines.set(key, foot);
  return foot;
}

/** Ordered candidates per pose; the first one that exists wins. */
type Candidate = { png: HeroPose } | { anim: true } | { firstRunFrame: true };
const CHAINS: Record<HeroPose, Candidate[]> = {
  idle: [{ png: 'idle' }],
  run: [{ anim: true }, { png: 'run' }, { png: 'idle' }],
  jump: [{ png: 'jump' }, { png: 'run' }, { firstRunFrame: true }, { png: 'idle' }],
  attack: [{ png: 'attack' }, { png: 'idle' }],
};

/** Picks the art for a pose, falling back to the procedural `fallbackFrame` if no PNG exists. */
export function resolveHeroLook(scene: Phaser.Scene, pose: HeroPose, fallbackFrame: HeroFrame): HeroLook {
  const png = { scale: HERO_ART.scale, body: HERO_ART.body };
  const runAnim = scene.anims.exists(HERO_RUN_ANIM) ? scene.anims.get(HERO_RUN_ANIM) : null;
  for (const c of CHAINS[pose]) {
    if ('png' in c) {
      const { key } = HERO_PNG[c.png];
      if (hasPng(scene, key)) return { ...png, key, footY: footLines.get(key) ?? scene.textures.getFrame(key).height };
    } else if (runAnim && runAnim.frames.length) {
      const key = runAnim.frames[0].textureKey;
      const footY = footLines.get(HERO_RUN_ANIM) ?? scene.textures.getFrame(key).height;
      return 'anim' in c ? { ...png, key, anim: HERO_RUN_ANIM, footY } : { ...png, key, footY };
    }
  }
  return { key: 'hero', frame: fallbackFrame, scale: 1, body: HERO_ART.fallbackBody, footY: 24 };
}
