/**
 * Hero artwork: three PNG poses loaded from public/assets, with a per-pose fallback
 * to the procedural sprite sheet from Textures.ts if a file is missing or broken.
 */
import Phaser from 'phaser';
import { HERO_ART } from '../config';
import type { HeroFrame } from './Textures';

export type HeroPose = 'idle' | 'run' | 'attack';

/** Texture key and file for every pose. */
export const HERO_PNG: Record<HeroPose, { key: string; url: string }> = {
  idle: { key: 'hero_idle', url: 'assets/hero_idle.png' },
  run: { key: 'hero_run', url: 'assets/hero_run.png' },
  attack: { key: 'hero_attack', url: 'assets/hero_attack.png' },
};

export interface HeroLook {
  key: string;
  frame?: string;
  /** Display scale for this texture. */
  scale: number;
  /** Physics hitbox in world pixels. */
  body: { w: number; h: number };
}

/** Queue the PNGs in a scene's preload(). Missing files are reported, not fatal. */
export function preloadHeroSprites(scene: Phaser.Scene): void {
  scene.load.on(Phaser.Loader.Events.FILE_LOAD_ERROR, (file: Phaser.Loader.File) => {
    if (Object.values(HERO_PNG).some((p) => p.key === file.key)) {
      console.warn(`[hero] Could not load ${file.src} — using fallback art for this pose.`);
    }
  });
  for (const { key, url } of Object.values(HERO_PNG)) scene.load.image(key, url);
}

/** Force nearest-neighbour sampling on the loaded PNGs (crisp pixels when scaled). */
export function configureHeroSprites(scene: Phaser.Scene): void {
  for (const { key } of Object.values(HERO_PNG)) {
    if (hasPng(scene, key)) scene.textures.get(key).setFilter(Phaser.Textures.FilterMode.NEAREST);
  }
}

function hasPng(scene: Phaser.Scene, key: string): boolean {
  // A failed load leaves no texture (or Phaser's '__MISSING' placeholder).
  return scene.textures.exists(key) && scene.textures.get(key).key !== '__MISSING';
}

/**
 * Picks the art for a pose. Fallback chain: the pose's PNG → hero_idle.png →
 * the procedural sprite frame `fallbackFrame`.
 */
export function resolveHeroLook(scene: Phaser.Scene, pose: HeroPose, fallbackFrame: HeroFrame): HeroLook {
  for (const p of [pose, 'idle'] as const) {
    const { key } = HERO_PNG[p];
    if (hasPng(scene, key)) return { key, scale: HERO_ART.scale, body: HERO_ART.body };
  }
  return { key: 'hero', frame: fallbackFrame, scale: 1, body: HERO_ART.fallbackBody };
}
